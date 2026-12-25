import { connection, http } from '@kit.NetworkKit';
import { fileIo as fs, fileUri } from '@kit.CoreFileKit';
import { image } from '@kit.ImageKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { Artwork } from '../model/Catalog';
import { store } from './ArtStore';

interface Creator {
  description: string;
}

interface WebImage {
  url: string;
  width: number;
  height: number;
}

interface Versions {
  web: WebImage;
}

interface MuseumWork {
  id: number;
  accession_number: string;
  share_license_status: string;
  title: string;
  creation_date: string;
  creators: Creator[];
  images: Versions;
}

interface ResponseBody {
  data: MuseumWork;
}

export interface MuseumItem {
  title: string;
  creator: string;
  date: string;
  uri: string;
}

const TAG: string = 'ArtCluesMuseum';

function sameProportions(width: number, height: number, ratio: number): boolean {
  // 馆方 CDN 可能按长边缩放并取整，容许百分之一的比例误差。
  return width > 0 && height > 0 && Math.abs(width / height / ratio - 1) <= 0.01;
}

function validate(work: Artwork, source: MuseumWork): void {
  const picture = source.images.web;
  const creator = source.creators[0].description;
  // 题目坐标依赖指定的原图。拒绝馆藏变更、授权变化或与预设图幅不符的替代图。
  if (source.id !== work.id || source.accession_number !== work.accession ||
    source.share_license_status !== 'CC0' || typeof source.title !== 'string' || !source.title.trim() ||
    typeof creator !== 'string' || !creator.trim() ||
    typeof source.creation_date !== 'string' || !source.creation_date.trim() ||
    !sameProportions(picture.width, picture.height, work.ratio) ||
    picture.url !== 'https://openaccess-cdn.clevelandart.org/' + work.accession + '/' + work.accession + '_web.jpg') {
    throw new Error('馆藏数据不匹配');
  }
}

async function request(url: string, kind: http.HttpDataType): Promise<http.HttpResponse> {
  const client = http.createHttp();
  try {
    const response = await client.request(url, {
      method: http.RequestMethod.GET, expectDataType: kind, usingCache: false,
      connectTimeout: 6000, readTimeout: 12000, maxLimit: 8 * 1024 * 1024
    });
    if (response.responseCode !== 200) {
      throw new Error('HTTP ' + response.responseCode);
    }
    return response;
  } finally {
    client.destroy();
  }
}

export async function available(): Promise<boolean> {
  try {
    return await connection.hasDefaultNet();
  } catch {
    // 网络状态不可读时仍尝试实际请求。
    return true;
  }
}

export async function fetchInfo(work: Artwork): Promise<MuseumWork> {
  const response = await request('https://openaccess-api.clevelandart.org/api/artworks/' + work.id,
    http.HttpDataType.STRING);
  const body = JSON.parse(response.result as string) as ResponseBody;
  validate(work, body.data);
  try {
    await store.cache(work.id, JSON.stringify(body.data));
  } catch (error) {
    hilog.warn(0x0000, TAG, '作品 %{public}d 的资料缓存失败 %{public}d', work.id, (error as BusinessError).code);
  }
  return body.data;
}

export function describe(data: MuseumWork): MuseumItem {
  return { title: data.title, creator: data.creators[0].description, date: data.creation_date, uri: '' };
}

function itemOf(data: MuseumWork, path: string): MuseumItem {
  const item = describe(data);
  item.uri = fileUri.getUriFromPath(path);
  return item;
}

function pathOf(directory: string, id: number): string {
  return directory + '/art_' + id + '.jpg';
}

export async function cachedItem(directory: string, work: Artwork): Promise<MuseumItem | undefined> {
  const json = await store.metadata(work.id);
  const path = pathOf(directory, work.id);
  if (!json) {
    return undefined;
  }
  const data = JSON.parse(json) as MuseumWork;
  validate(work, data);
  try {
    return await fs.access(path) ? itemOf(data, path) : describe(data);
  } catch {
    return describe(data);
  }
}

export async function fetchImage(directory: string, data: MuseumWork): Promise<string> {
  const web = data.images.web;
  let buffer: ArrayBuffer;
  try {
    const response = await request(web.url, http.HttpDataType.ARRAY_BUFFER);
    if (!(response.result instanceof ArrayBuffer)) {
      throw new Error('图像响应不是二进制');
    }
    buffer = response.result;
  } catch (error) {
    const failure = error as BusinessError;
    hilog.warn(0x0000, TAG, '作品 %{public}d CDN 下载失败 %{public}s', data.id, failure.message);
    throw new Error('图片服务器暂时不可达');
  }

  try {
    const bytes = new Uint8Array(buffer);
    if (bytes.length < 4 || bytes[0] !== 255 || bytes[1] !== 216) {
      throw new Error('图像响应不是 JPEG');
    }
    const source = image.createImageSource(buffer);
    try {
      const info = await source.getImageInfo();
      if (!sameProportions(info.size.width, info.size.height, web.width / web.height)) {
        throw new Error('收到的画幅比例与馆藏资料不符');
      }
    } finally {
      await source.release();
    }
  } catch (error) {
    hilog.warn(0x0000, TAG, '作品 %{public}d 图像校验失败 %{public}s', data.id, (error as BusinessError).message);
    throw new Error('馆方图片格式或比例异常');
  }

  const path = pathOf(directory, data.id);
  const temp = path + '.' + Date.now() + '.part';
  try {
    const file = await fs.open(temp, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
    try {
      if (await fs.write(file.fd, buffer) !== buffer.byteLength) {
        throw new Error('图片缓存未写完');
      }
    } finally {
      await fs.close(file);
    }
    await fs.rename(temp, path);
  } catch (error) {
    await fs.unlink(temp).catch(() => {});
    hilog.warn(0x0000, TAG, '作品 %{public}d 缓存写入失败 %{public}s', data.id, (error as BusinessError).message);
    throw new Error('本机图片缓存写入失败');
  }
  hilog.info(0x0000, TAG, '作品 %{public}d 已下载 %{public}d 字节', data.id, buffer.byteLength);
  return fileUri.getUriFromPath(path);
}
