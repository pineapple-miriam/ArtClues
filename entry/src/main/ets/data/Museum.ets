import { connection, http } from '@kit.NetworkKit';
import { fileIo as fs, fileUri } from '@kit.CoreFileKit';
import { image } from '@kit.ImageKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { Artwork } from '../model/Catalog';
import { store } from './ArtStore';

// 馆方作品接口在 data 内返回作者列表和多种图片。
// 这里只声明展示与校验用到的字段，网络对象不直接当作本地题库。
interface Creator {
  description: string;
}

// 这里的尺寸是馆方标注的网页图尺寸，实际下载后还会再读图像头核对。
interface WebImage {
  url: string;
  width: number;
  height: number;
}

interface Versions {
  web: WebImage;
}

// id 标识馆方接口中的作品，accession_number 标识登记号。
// 二者同时对应题库记录，才能把网上资料关联到当前线索。
interface MuseumWork {
  id: number;
  accession_number: string;
  share_license_status: string;
  title: string;
  creation_date: string;
  creators: Creator[];
  images: Versions;
}

// 在线响应有外层 data 字段，入库时仅保存内层作品对象。
interface ResponseBody {
  data: MuseumWork;
}

// 组件只接收标题、首位作者描述、创作时间和可显示的本地 URI。
// uri 为空时资料仍可展示，原画由组件从包内媒体资源取得。
export interface MuseumItem {
  title: string;
  creator: string;
  date: string;
  uri: string;
}

// 方便在 HiLog 中按标签区分下载、图片校验和落盘三个阶段的异常。
const TAG: string = 'ArtCluesMuseum';

// 线索位置用相对坐标标注，等比例缩放并不改变目标在画中的位置。
function sameProportions(width: number, height: number, ratio: number): boolean {
  // 馆方 CDN 可能按长边缩放并取整，容许百分之一的比例误差。
  return width > 0 && height > 0 && Math.abs(width / height / ratio - 1) <= 0.01;
}

// JSON 类型断言不会验证运行时数据，联网响应和缓存读取都需经过此检查。
// 结构缺失时访问字段可能抛错，由上层刷新流程切换到可用的本地内容。
function validate(work: Artwork, source: MuseumWork): void {
  const picture = source.images.web;
  const creator = source.creators[0].description;
  // 题目坐标依赖指定的原图。拒绝馆藏变更、授权变化或与预设图幅不符的替代图。
  // 同时检查登记号、授权标识和非空文本，避免把错误条目写入馆藏缓存。
  // 仅接受该登记号在指定 HTTPS 域名下的网页图路径。
  if (source.id !== work.id || source.accession_number !== work.accession ||
    source.share_license_status !== 'CC0' || typeof source.title !== 'string' || !source.title.trim() ||
    typeof creator !== 'string' || !creator.trim() ||
    typeof source.creation_date !== 'string' || !source.creation_date.trim() ||
    !sameProportions(picture.width, picture.height, work.ratio) ||
    picture.url !== 'https://openaccess-cdn.clevelandart.org/' + work.accession + '/' + work.accession + '_web.jpg') {
    throw new Error('馆藏数据不匹配');
  }
}

// 资料请求读取字符串，图片请求读取二进制，共用超时、状态码和大小限制。
// 刷新时跳过 HTTP 自带缓存，页面上的缓存标识专指本应用保存的副本。
async function request(url: string, kind: http.HttpDataType): Promise<http.HttpResponse> {
  const client = http.createHttp();
  try {
    const response = await client.request(url, {
      method: http.RequestMethod.GET, expectDataType: kind, usingCache: false,
      // 连接和读取超时分别为 6 秒、12 秒，单次响应限制为 8 MiB。
      connectTimeout: 6000, readTimeout: 12000, maxLimit: 8 * 1024 * 1024
    });
    // 本流程只接受完整的成功响应，错误页不能当成馆藏内容继续解析。
    if (response.responseCode !== 200) {
      throw new Error('HTTP ' + response.responseCode);
    }
    return response;
  } finally {
    // 每次请求独占客户端，异常和提前返回都要释放底层连接资源。
    client.destroy();
  }
}

// 默认网络存在只表示可以尝试联网，馆方接口与图片服务器仍可能分别失败。
export async function available(): Promise<boolean> {
  try {
    return await connection.hasDefaultNet();
  } catch {
    // 网络状态不可读时仍尝试实际请求。
    return true;
  }
}

// 请求参数仅包含公开的作品编号，个人笔记和作答记录保留在本机。
export async function fetchInfo(work: Artwork): Promise<MuseumWork> {
  const response = await request('https://openaccess-api.clevelandart.org/api/artworks/' + work.id,
    http.HttpDataType.STRING);
  const body = JSON.parse(response.result as string) as ResponseBody;
  // 先核对馆藏再写库，错误响应不能覆盖原有资料。
  validate(work, body.data);
  try {
    await store.cache(work.id, JSON.stringify(body.data));
  // 缓存失败不影响刚取得的有效资料，页面照常展示并保留诊断日志。
  } catch (error) {
    hilog.warn(0x0000, TAG, '作品 %{public}d 的资料缓存失败 %{public}d', work.id, (error as BusinessError).code);
  }
  return body.data;
}

// 资料先于图片到达，先生成无需文件路径的展示数据。
export function describe(data: MuseumWork): MuseumItem {
  return { title: data.title, creator: data.creators[0].description, date: data.creation_date, uri: '' };
}

// Image 读取本机文件需要 URI，文件系统则使用沙箱绝对路径。
function itemOf(data: MuseumWork, path: string): MuseumItem {
  const item = describe(data);
  item.uri = fileUri.getUriFromPath(path);
  return item;
}

// 同一件作品重复刷新时复用文件名，避免每次下载都留下一张旧图。
function pathOf(directory: string, id: number): string {
  return directory + '/art_' + id + '.jpg';
}

// 资料保存在关系库里，图片放在可清理的缓存目录。
// 应用重启后这两份数据不一定同时存在，所以分别检查。
export async function cachedItem(directory: string, work: Artwork): Promise<MuseumItem | undefined> {
  const json = await store.metadata(work.id);
  const path = pathOf(directory, work.id);
  if (!json) {
    return undefined;
  }
  const data = JSON.parse(json) as MuseumWork;
  // 旧缓存也要符合当前目录中的作品编号、授权和画幅约束。
  validate(work, data);
  try {
    // 文件缺失或暂时不可访问时仍返回作者与题名，页面可搭配内置图展示。
    return await fs.access(path) ? itemOf(data, path) : describe(data);
  } catch {
    return describe(data);
  }
}

// 图片下载只在资料检查通过后发起。将请求、解码和写入异常分开，
// 用户可以从提示中区分网络不可达、图片不合要求与设备缓存问题。
export async function fetchImage(directory: string, data: MuseumWork): Promise<string> {
  const web = data.images.web;
  let buffer: ArrayBuffer;
  try {
    const response = await request(web.url, http.HttpDataType.ARRAY_BUFFER);
    // 即使服务器返回成功，也需要确认响应能作为图片字节处理。
    if (!(response.result instanceof ArrayBuffer)) {
      throw new Error('图像响应不是二进制');
    }
    buffer = response.result;
  } catch (error) {
    // 日志保留具体原因，页面只接收便于理解的中文提示。
    const failure = error as BusinessError;
    hilog.warn(0x0000, TAG, '作品 %{public}d CDN 下载失败 %{public}s', data.id, failure.message);
    throw new Error('图片服务器暂时不可达');
  }

  try {
    // 检查 JPEG 起始标志，尽早排除扩展名正确但内容为错误页的响应。
    const bytes = new Uint8Array(buffer);
    if (bytes.length < 4 || bytes[0] !== 255 || bytes[1] !== 216) {
      throw new Error('图像响应不是 JPEG');
    }
    // 用 ImageKit 读取实际宽高，避免只看扩展名或元数据就接受替换图。
    const source = image.createImageSource(buffer);
    try {
      const info = await source.getImageInfo();
      // 已知馆藏的比例在 validate 中核过，这里再比较下载文件与接口声明。
      if (!sameProportions(info.size.width, info.size.height, web.width / web.height)) {
        throw new Error('收到的画幅比例与馆藏资料不符');
      }
    } finally {
      // 比例不符时也要释放解码资源，连续重试不会一直持有图像源。
      await source.release();
    }
  } catch (error) {
    hilog.warn(0x0000, TAG, '作品 %{public}d 图像校验失败 %{public}s', data.id, (error as BusinessError).message);
    throw new Error('馆方图片格式或比例异常');
  }

  // 临时文件与目标文件放在同一目录，成功写完再更名。
  // 这样读取旧缓存的页面不会看到正在写入的半幅图。
  const path = pathOf(directory, data.id);
  const temp = path + '.' + Date.now() + '.part';
  try {
    const file = await fs.open(temp, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
    try {
      // 写入量按字节核对，空间不足导致的短写也算失败。
      if (await fs.write(file.fd, buffer) !== buffer.byteLength) {
        throw new Error('图片缓存未写完');
      }
    } finally {
      await fs.close(file);
    }
    // 先关闭句柄再替换正式文件，后续刷新和相册导出都读取同一份内容。
    await fs.rename(temp, path);
  } catch (error) {
    // 临时文件可能尚未创建，清理失败不能掩盖原始的写入异常。
    await fs.unlink(temp).catch(() => {});
    hilog.warn(0x0000, TAG, '作品 %{public}d 缓存写入失败 %{public}s', data.id, (error as BusinessError).message);
    throw new Error('本机图片缓存写入失败');
  }
  // 记录公开馆藏编号和文件大小，便于区分在线下载与直接显示本地图。
  hilog.info(0x0000, TAG, '作品 %{public}d 已下载 %{public}d 字节', data.id, buffer.byteLength);
  return fileUri.getUriFromPath(path);
}
