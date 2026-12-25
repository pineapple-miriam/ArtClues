import { connection, http } from '@kit.NetworkKit';
import { fileIo as fs, fileUri } from '@kit.CoreFileKit';
import { image } from '@kit.ImageKit';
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

function validate(work: Artwork, source: MuseumWork): void {
  const picture = source.images.web;
  const creator = source.creators[0].description;
  // 题目坐标依赖指定的原图。拒绝馆藏变更、授权变化或与预设图幅不符的替代图。
  if (source.id !== work.id || source.accession_number !== work.accession ||
    source.share_license_status !== 'CC0' || typeof source.title !== 'string' || !source.title.trim() ||
    typeof creator !== 'string' || !creator.trim() ||
    typeof source.creation_date !== 'string' || !source.creation_date.trim() ||
    !(picture.height > 0 && picture.width > 0 && Math.abs(picture.width / picture.height - work.ratio) < 0.001) ||
    picture.url !== 'https://openaccess-cdn.clevelandart.org/' + work.accession + '/' + work.accession + '_web.jpg') {
    throw new Error('馆藏数据不匹配');
  }
}

async function request(url: string, kind: http.HttpDataType): Promise<http.HttpResponse> {
  const client = http.createHttp();
  try {
    const response = await client.request(url, {
      method: http.RequestMethod.GET, expectDataType: kind, usingCache: false,
      connectTimeout: 5000, readTimeout: 9000, maxLimit: 8 * 1024 * 1024
    });
    if (response.responseCode !== 200) {
      throw new Error('馆藏请求失败');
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
  return body.data;
}

function itemOf(data: MuseumWork, path: string): MuseumItem {
  return {
    title: data.title, creator: data.creators[0].description, date: data.creation_date,
    uri: fileUri.getUriFromPath(path)
  };
}

function pathOf(directory: string, id: number): string {
  return directory + '/art_' + id + '.jpg';
}

export async function cachedItem(directory: string, work: Artwork): Promise<MuseumItem | undefined> {
  const json = await store.metadata(work.id);
  const path = pathOf(directory, work.id);
  if (!json || !(await fs.access(path))) {
    return undefined;
  }
  const data = JSON.parse(json) as MuseumWork;
  validate(work, data);
  return itemOf(data, path);
}

export async function fetchImage(directory: string, data: MuseumWork): Promise<MuseumItem> {
  const web = data.images.web;
  const response = await request(web.url, http.HttpDataType.ARRAY_BUFFER);
  const buffer = response.result as ArrayBuffer;
  const source = image.createImageSource(buffer);
  try {
    const info = await source.getImageInfo();
    if (info.size.width !== web.width || info.size.height !== web.height) {
      throw new Error('图像尺寸与馆藏信息不符');
    }
  } finally {
    await source.release();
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
  } catch {
    await fs.unlink(temp).catch(() => {});
    throw new Error('馆藏图片缓存写入失败');
  }
  await store.cache(data.id, JSON.stringify(data));
  return itemOf(data, path);
}
