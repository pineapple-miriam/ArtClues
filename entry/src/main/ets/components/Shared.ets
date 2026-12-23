export const INK: string = '#1B3932';
export const GREEN: string = '#145442';
export const MUTED: string = '#61706A';
export const PAPER: string = '#FAF7EF';
export const TINT: string = '#E2EDE4';
export const RUST: string = '#A24429';
export const GOLD: string = '#FFDD89';

@Component
export struct Header {
  stack: NavPathStack = new NavPathStack();
  label: ResourceStr = '';
  onBack?: () => void;
  @Prop locked: boolean = false;

  build() {
    Row({ space: 12 }) {
      Button('‹  返回')
        .fontSize(15).fontColor(GREEN).backgroundColor(TINT)
        .height(40).enabled(!this.locked).onClick(() => {
          if (this.onBack) {
            this.onBack();
          } else {
            this.stack.pop();
          }
        })
      Text(this.label).fontSize(18).fontWeight(FontWeight.Bold).fontColor(INK).layoutWeight(1)
    }
    .width('100%').padding({ left: 18, right: 18, top: 12, bottom: 10 }).backgroundColor(PAPER)
  }
}

@Component
export struct Notice {
  @Prop message: string = '';
  @Prop action: string = '重试';
  onAction: () => void = () => {};

  build() {
    Column({ space: 14 }) {
      Text(this.message).fontColor(MUTED).fontSize(16).textAlign(TextAlign.Center)
      Button(this.action).backgroundColor(GREEN).onClick(() => this.onAction())
    }.width('100%').padding(28)
  }
}

@Component
export struct WaitView {
  build() {
    LoadingProgress().width(44).height(44).color(GREEN).margin(24)
  }
}
