import { Artwork, CLUES } from '../model/Catalog';
import { available, cachedItem, describe, fetchImage, fetchInfo, MuseumItem } from '../data/Museum';
import { GREEN, MUTED, RUST, TINT } from './Shared';

@Component
export struct MuseumCaption {
  work: Artwork = CLUES[0].answer;
  compact: boolean = false;
  @Link uri: string;
  @State private item?: MuseumItem = undefined;
  @State private busy: boolean = true;
  @State private issue: string = '';
  @State private infoOnline: boolean = false;
  @State private imageOnline: boolean = false;
  private disposed: boolean = false;

  aboutToAppear(): void {
    this.disposed = false;
    this.refresh();
  }

  aboutToDisappear(): void {
    this.disposed = true;
  }

  private async refresh(): Promise<void> {
    this.busy = true;
    this.issue = '';
    this.infoOnline = false;
    this.imageOnline = false;
    try {
      const context = this.getUIContext().getHostContext();
      if (!context) {
        this.issue = '暂时无法读取本机目录';
        return;
      }
      if (!this.item) {
        try {
          const cached = await cachedItem(context.cacheDir, this.work);
          if (cached && !this.disposed) {
            this.item = cached;
            this.uri = cached.uri;
          }
        } catch {
          this.uri = '';
        }
      }
      if (!(await available())) {
        this.issue = '当前无网络，连接网络后可重试';
        return;
      }
      if (this.disposed) {
        return;
      }
      const data = await fetchInfo(this.work);
      if (this.disposed) {
        return;
      }
      this.item = describe(data);
      this.infoOnline = true;
      try {
        const freshUri = await fetchImage(context.cacheDir, data);
        if (!this.disposed) {
          this.uri = freshUri;
          this.imageOnline = true;
        }
      } catch (error) {
        this.issue = (error as Error).message;
      }
    } catch {
      this.issue = '馆藏资料请求失败';
    } finally {
      this.busy = false;
    }
  }

  private source(): string {
    const details = this.infoOnline ? '资料已联网' : (this.item ? '缓存资料' : '内置资料');
    const picture = !this.uri ? '内置图片' : (this.imageOnline ? '在线下载图片' : '缓存图片');
    return details + ' · ' + picture;
  }

  build() {
    Column({ space: 7 }) {
      Row({ space: 8 }) {
        if (this.busy) {
          LoadingProgress().width(18).height(18).color(GREEN)
        }
        Text(this.busy ? '正在联网更新馆藏…' : this.source())
          .fontSize(14).fontColor(GREEN).layoutWeight(1)
        Button('联网刷新')
          .fontSize(14).height(36).fontColor(GREEN).backgroundColor(TINT)
          .enabled(!this.busy).onClick(() => this.refresh())
      }.width('100%')
      if (!this.busy && this.issue) {
        Text(this.issue).fontSize(13).fontColor(RUST)
      } else if (!this.busy && this.imageOnline && !this.uri) {
        Text('设备无法显示下载图，已切换内置图片').fontSize(13).fontColor(RUST)
      }
      if (this.compact) {
        Text('封面  ·  ' + (this.item ? this.item.title : this.work.title))
          .fontSize(13).fontColor(MUTED)
      } else {
        Text(this.item ? this.item.title : this.work.original).fontColor(MUTED).fontSize(15)
        if (this.item) {
          Text(this.item.creator + '  ·  ' + this.item.date).fontColor(MUTED).fontSize(14)
        }
        Text('克利夫兰艺术博物馆   ·   ' + this.work.accession + '   ·   CC0').fontColor(MUTED).fontSize(13)
      }
    }.width('100%').alignItems(HorizontalAlign.Start)
  }
}
