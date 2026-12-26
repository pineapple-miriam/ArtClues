import { common } from '@kit.AbilityKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { Artwork } from '../model/Catalog';

// 导出完整的作品文件。橙点、金圈和文字位于界面层，不进入输出图片。
// 来源优先与当前展示一致，传入空 URI 时使用应用自带的媒体资源。
async function readPicture(context: common.UIAbilityContext, work: Artwork, uri: string): Promise<ArrayBuffer> {
  if (uri) {
    const source = await fs.open(uri, fs.OpenMode.READ_ONLY);
    try {
      // 文件大小决定缓冲区长度，必须读满才能继续申请相册条目。
      const size = (await fs.stat(source.fd)).size;
      const bytes = new ArrayBuffer(size);
      if (size === 0 || await fs.read(source.fd, bytes) !== size) {
        throw new Error('图片缓存不完整');
      }
      return bytes;
    } finally {
      // 即使读取失败也关闭源文件，避免重试时累积打开的句柄。
      await fs.close(source);
    }
  }
  // 资源管理器返回的 Uint8Array 可能只是底层缓冲区的一个片段。
  // 按起始偏移和有效长度切片，保证写出的文件只含当前图片。
  const local = await context.resourceManager.getMediaContent(work.image);
  return local.buffer.slice(local.byteOffset, local.byteOffset + local.byteLength) as ArrayBuffer;
}

// 仅从 SaveButton 的临时授权成功回调进入，先读取完整图片再创建相册条目。
export async function saveToAlbum(context: common.UIAbilityContext, work: Artwork, uri: string): Promise<void> {
  const bytes = await readPicture(context, work, uri);
  // 系统临时授权由详情页检查，这里负责创建和写入图片资源。
  const helper = photoAccessHelper.getPhotoAccessHelper(context);
  try {
    // 当前目录中的内置图和已校验的馆方图都是 JPEG，创建同格式相册资源。
    const asset = await helper.createAsset(photoAccessHelper.PhotoType.IMAGE, 'jpg');
    const file = await fs.open(asset, fs.OpenMode.WRITE_ONLY);
    try {
      // 只有完整写入才向上层报告成功，异常交给详情页显示提示。
      if (await fs.write(file.fd, bytes) !== bytes.byteLength) {
        throw new Error('图片未完整写入');
      }
    } finally {
      // 先关闭目标文件，再由外层 finally 释放相册访问对象。
      await fs.close(file);
    }
  } finally {
    await helper.release();
  }
}
