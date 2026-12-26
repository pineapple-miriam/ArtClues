// 页面和复用组件共享同一套色值。深色用于文字和操作，浅色用于画布与选项。
// 金色对应答案区，锈色用于提示异常或需要注意的操作。
export const INK: string = '#1B3932';
export const GREEN: string = '#145442';
export const MUTED: string = '#61706A';
export const PAPER: string = '#FAF7EF';
export const TINT: string = '#E2EDE4';
export const RUST: string = '#A24429';
export const GOLD: string = '#FFDD89';

// 子页面共用标题栏，接入首页创建的导航栈。
// 标题可使用资源字符串或来自题库的名称。
@Component
export struct Header {
  stack: NavPathStack = new NavPathStack();
  label: ResourceStr = '';
  // 详情页可提供离开前检查，未提供回调的页面直接退栈。
  onBack?: () => void;
  // 交卷时由答题页锁定返回按钮，同时在页面内处理系统返回。
  @Prop locked: boolean = false;

  build() {
    Row({ space: 12 }) {
      Button('‹  返回')
        .fontSize(15).fontColor(GREEN).backgroundColor(TINT)
        .height(40).enabled(!this.locked).onClick(() => {
          // 自定义回调负责决定是否退栈，避免确认弹窗出现前就退出。
          if (this.onBack) {
            this.onBack();
          } else {
            this.stack.pop();
          }
        })
      // 标题占用返回键之外的剩余空间，适应不同宽度的窗口。
      Text(this.label).fontSize(18).fontWeight(FontWeight.Bold).fontColor(INK).layoutWeight(1)
    }
    .width('100%').padding({ left: 18, right: 18, top: 12, bottom: 10 }).backgroundColor(PAPER)
  }
}

// 空列表与加载失败共用提示区。页面传入相应动作，
// 例如读库失败时重试，尚无记录时返回展厅。
@Component
export struct Notice {
  // 提示文本与按钮标题由父页面传入，加载失败和空列表可以分别说明原因。
  @Prop message: string = '';
  @Prop action: string = '重试';
  // 组件只分发点击，实际重试逻辑留在拥有数据的页面。
  onAction: () => void = () => {};

  build() {
    Column({ space: 14 }) {
      Text(this.message).fontColor(MUTED).fontSize(16).textAlign(TextAlign.Center)
      Button(this.action).backgroundColor(GREEN).onClick(() => this.onAction())
    }.width('100%').padding(28)
  }
}

// 等待异步读库时显示占位，避免把加载中的列表误判为空。
// 读取完成后由父页按成功、失败或无内容切换显示。
@Component
export struct WaitView {
  build() {
    LoadingProgress().width(44).height(44).color(GREEN).margin(24)
  }
}
