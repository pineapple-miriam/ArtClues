import { common } from '@kit.AbilityKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { Artwork } from '../model/Catalog';

async function readPicture(context: common.UIAbilityContext, work: Artwork, uri: string): Promise<ArrayBuffer> {
  if (uri) {
    const source = await fs.open(uri, fs.OpenMode.READ_ONLY);
    try {
      const size = (await fs.stat(source.fd)).size;
      const bytes = new ArrayBuffer(size);
      if (size === 0 || await fs.read(source.fd, bytes) !== size) {
        throw new Error('图片缓存不完整');
      }
      return bytes;
    } finally {
      await fs.close(source);
    }
  }
  const local = await context.resourceManager.getMediaContent(work.image);
  return local.buffer.slice(local.byteOffset, local.byteOffset + local.byteLength) as ArrayBuffer;
}

// 仅从 SaveButton 的临时授权成功回调进入，先读取完整图片再创建相册条目。
export async function saveToAlbum(context: common.UIAbilityContext, work: Artwork, uri: string): Promise<void> {
  const bytes = await readPicture(context, work, uri);
  const helper = photoAccessHelper.getPhotoAccessHelper(context);
  try {
    const asset = await helper.createAsset(photoAccessHelper.PhotoType.IMAGE, 'jpg');
    const file = await fs.open(asset, fs.OpenMode.WRITE_ONLY);
    try {
      if (await fs.write(file.fd, bytes) !== bytes.byteLength) {
        throw new Error('图片未完整写入');
      }
    } finally {
      await fs.close(file);
    }
  } finally {
    await helper.release();
  }
}
