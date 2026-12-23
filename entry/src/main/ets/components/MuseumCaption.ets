import { Artwork, CLUES } from '../model/Catalog';
import { available, cachedItem, fetchImage, fetchInfo, MuseumItem } from '../data/Museum';
import { GREEN, MUTED, RUST, TINT } from './Shared';

@Component
export struct MuseumCaption {
  work: Artwork = CLUES[0].answer;
  compact: boolean = false;
  @Link uri: string;
  @State private item?: MuseumItem = undefined;
  @State private busy: boolean = true;
  @State private issue: string = '';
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
        this.issue = '当前离线';
        return;
      }
      if (this.disposed) {
        return;
      }
      const data = await fetchInfo(this.work);
      if (this.disposed) {
        return;
      }
      try {
        const fresh = await fetchImage(context.cacheDir, data);
        if (!this.disposed) {
          this.item = fresh;
          this.uri = fresh.uri;
        }
      } catch {
        this.issue = '馆藏图片加载失败';
      }
    } catch {
      this.issue = '馆藏资料请求失败';
    } finally {
      this.busy = false;
    }
  }

  private status(): string {
    if (this.busy) {
      return '正在更新馆藏…';
    }
    if (this.item && !this.uri) {
      return '图片无法显示 · 已切换内置图';
    }
    if (this.issue) {
      return this.issue + (this.uri ? ' · 使用本机缓存' : ' · 使用内置馆藏');
    }
    return '在线馆藏  ·  CC0';
  }

  build() {
    Column({ space: 7 }) {
      Row({ space: 8 }) {
        if (this.busy) {
          LoadingProgress().width(18).height(18).color(GREEN)
        }
        Text(this.status()).fontSize(14).fontColor(this.issue ? RUST : GREEN).layoutWeight(1)
        Button(this.issue || (!this.busy && !this.uri) ? '重试' : '刷新')
          .fontSize(14).height(36).fontColor(GREEN).backgroundColor(TINT)
          .enabled(!this.busy).onClick(() => this.refresh())
      }.width('100%')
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
