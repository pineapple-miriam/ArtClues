import { Artwork, CLUES } from '../model/Catalog';
import { available, cachedItem, describe, fetchImage, fetchInfo, MuseumItem } from '../data/Museum';
import { GREEN, MUTED, RUST, TINT } from './Shared';

// 展厅封面和作品详情共用同一套加载过程。
// compact 只控制文案密度，两种视图的缓存和错误处理一致。
@Component
export struct MuseumCaption {
  work: Artwork = CLUES[0].answer;
  compact: boolean = false;
  // 父页面持有图片 URI。下载成功时更新父页，图片解码失败时父页可清空它。
  @Link uri: string;
  @State private item?: MuseumItem = undefined;
  @State private busy: boolean = true;
  @State private issue: string = '';
  // 接口与图片服务器是两次请求，资料更新成功不代表本次图片也下载成功。
  @State private infoOnline: boolean = false;
  @State private imageOnline: boolean = false;
  // 等待网络期间页面可能已退出。用生命周期标志阻止迟到的结果替换画面。
  private disposed: boolean = false;

  // 首次显示就加载资料，内置作品可先参与布局。
  aboutToAppear(): void {
    this.disposed = false;
    this.refresh();
  }

  // 离页后不再启动后续图片请求，已发出的请求由数据层负责释放。
  aboutToDisappear(): void {
    this.disposed = true;
  }

  // 初次显示和手动重试共用此入口。
  // 每轮重置在线状态，保留上一次可显示的作品和图片，避免刷新时闪白。
  private async refresh(): Promise<void> {
    this.busy = true;
    this.issue = '';
    this.infoOnline = false;
    this.imageOnline = false;
    try {
      // 缓存目录由当前应用上下文提供，获取失败时保留包内画作。
      const context = this.getUIContext().getHostContext();
      if (!context) {
        this.issue = '暂时无法读取本机目录';
        return;
      }
      // 初次读取先显示上一次缓存，重试时已有资料就不用重新读库。
      if (!this.item) {
        try {
          const cached = await cachedItem(context.cacheDir, this.work);
          // 缓存的元数据与文件可能只有一份可用，空 URI 表示继续使用内置图片。
          if (cached && !this.disposed) {
            // 先把资料和本地路径一起交给界面，避免用无来源的图像覆盖当前封面。
            this.item = cached;
            this.uri = cached.uri;
          }
        } catch {
          // 缓存无法解析时清除文件引用，仍继续请求新的馆方数据。
          this.uri = '';
        }
      }
      // 已确认没有默认网络时立即反馈，避免等待两次请求超时。
      if (!(await available())) {
        this.issue = '当前无网络，连接网络后可重试';
        return;
      }
      if (this.disposed) {
        return;
      }
      // 先获取并核对作品信息，再根据已校验的地址请求图片。
      const data = await fetchInfo(this.work);
      if (this.disposed) {
        return;
      }
      // 先发布题名和作者。即使下一步失败，最新的文字资料也可继续显示。
      this.item = describe(data);
      this.infoOnline = true;
      try {
        // 图片完成校验并落盘后才返回 URI，父组件随后切换图源。
        const freshUri = await fetchImage(context.cacheDir, data);
        if (!this.disposed) {
          this.uri = freshUri;
          // 本轮只有新文件路径已交给父组件时才标为在线下载。
          this.imageOnline = true;
        }
      } catch (error) {
        // 图片失败只更新提示，不覆盖已有的在线资料或可用图片。
        this.issue = (error as Error).message;
      }
    } catch {
      // 这里处理外层的资料请求异常，避免把所有故障都显示成整机断网。
      this.issue = '馆藏资料请求失败';
    } finally {
      // 任一阶段提前退出都要恢复刷新按钮，用户可在网络恢复后重试。
      this.busy = false;
    }
  }

  // 来源按本次刷新结果分别计算，允许出现“资料已联网”和“缓存图片”的组合。
  // 图片 URI 被父页清空时优先显示实际使用的内置来源。
  private source(): string {
    const details = this.infoOnline ? '资料已联网' : (this.item ? '缓存资料' : '内置资料');
    // 缓存路径仍在且本轮未完成下载时，图片来源应标明为缓存。
    const picture = !this.uri ? '内置图片' : (this.imageOnline ? '在线下载图片' : '缓存图片');
    return details + ' · ' + picture;
  }

  build() {
    Column({ space: 7 }) {
      Row({ space: 8 }) {
        // 请求期间明确显示进度，同一组件不允许重复启动刷新。
        if (this.busy) {
          LoadingProgress().width(18).height(18).color(GREEN)
        }
        Text(this.busy ? '正在联网更新馆藏…' : this.source())
          .fontSize(14).fontColor(GREEN).layoutWeight(1)
        Button('联网刷新')
          .fontSize(14).height(36).fontColor(GREEN).backgroundColor(TINT)
          .enabled(!this.busy).onClick(() => this.refresh())
      }.width('100%')
      // 优先展示具体的失败原因。若下载成功后才解码失败，单独说明图片回退。
      if (!this.busy && this.issue) {
        Text(this.issue).fontSize(13).fontColor(RUST)
      } else if (!this.busy && this.imageOnline && !this.uri) {
        Text('设备无法显示下载图，已切换内置图片').fontSize(13).fontColor(RUST)
      }
      // 首页只保留封面题名，详情页补充作者、年代、登记号与授权来源。
      if (this.compact) {
        Text('封面  ·  ' + (this.item ? this.item.title : this.work.title))
          .fontSize(13).fontColor(MUTED)
      } else {
        // 未取得在线资料时，英文题名来自题库，中文题名由详情页单独显示。
        Text(this.item ? this.item.title : this.work.original).fontColor(MUTED).fontSize(15)
        if (this.item) {
          Text(this.item.creator + '  ·  ' + this.item.date).fontColor(MUTED).fontSize(14)
        }
        // 登记号与馆方作品页一一对应，方便按图核对素材出处。
        Text('克利夫兰艺术博物馆   ·   ' + this.work.accession + '   ·   CC0').fontColor(MUTED).fontSize(13)
      }
    }.width('100%').alignItems(HorizontalAlign.Start)
  }
}
