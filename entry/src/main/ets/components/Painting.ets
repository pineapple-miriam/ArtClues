import { Artwork, Clue, CLUES } from '../model/Catalog';
import { cropFor, inTarget } from '../model/Game';
import { GOLD, GREEN } from './Shared';

@Component
export struct DetailCrop {
  clue: Clue = CLUES[0];
  @Prop hints: number = 0;
  ratio: number = 1.75;

  build() {
    Stack() {
      // 按视窗的宽高分别反向放大，抵消 Fill 拉伸，缩放中心由裁剪起点反推。
      Image(this.clue.answer.image)
        .width('100%').height('100%').objectFit(ImageFit.Fill)
        .scale({
          x: 1 / cropFor(this.clue, this.hints, this.ratio).width,
          y: 1 / cropFor(this.clue, this.hints, this.ratio).height,
          centerX: this.pivot(true), centerY: this.pivot(false)
        })
        .animation({ duration: 360, curve: Curve.EaseOut })
    }
    .width('100%').aspectRatio(this.ratio).clip(true).borderRadius(12)
  }

  private pivot(horizontal: boolean): string {
    const crop = cropFor(this.clue, this.hints, this.ratio);
    const fraction = horizontal ? crop.left / (1 - crop.width) : crop.top / (1 - crop.height);
    return (fraction * 100) + '%';
  }
}

@Component
export struct Painting {
  @Prop work: Artwork = CLUES[0].answer;
  @Prop x: number = -1;
  @Prop y: number = -1;
  clue?: Clue;
  @Prop zoom: boolean = false;
  @Prop uri: string = '';
  onBroken: () => void = () => {};
  onMark: (x: number, y: number) => void = () => {};
  onDiscover: () => void = () => {};
  private frameWidth: number = 0;
  private frameHeight: number = 0;

  private handle(event: ClickEvent): void {
    if (this.zoom || this.frameWidth <= 0 || this.frameHeight <= 0) {
      return;
    }
    const x = event.x / this.frameWidth;
    const y = event.y / this.frameHeight;
    if (x < 0 || y < 0 || x > 1 || y > 1) {
      return;
    }
    if (!this.clue) {
      this.onMark(x, y);
    } else if (inTarget(this.clue, x, y)) {
      this.onDiscover();
    }
  }

  @Builder
  target(clue: Clue) {
    Ellipse()
      .width((200 * clue.radiusX) + '%').height((200 * clue.radiusY) + '%')
      .fill('#33FFD477').stroke(GOLD).strokeWidth(3)
      .position({ x: (100 * (clue.centerX - clue.radiusX)) + '%', y: (100 * (clue.centerY - clue.radiusY)) + '%' })
      .opacity(this.zoom ? 0 : 1).animation({ duration: 160, delay: 600 })
      .hitTestBehavior(HitTestMode.None)
  }

  private pivot(horizontal: boolean): string {
    if (!this.clue) {
      return '50%';
    }
    const crop = cropFor(this.clue, 0, this.work.ratio);
    return ((horizontal ? crop.left : crop.top) * 100 / (1 - crop.height)) + '%';
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Image(this.uri || this.work.image)
        .width('100%').height('100%').objectFit(ImageFit.Fill)
        .onError(() => { if (this.uri) { this.onBroken(); } })
        .scale({ x: this.zoom ? 1 / 0.14 : 1, y: this.zoom ? 1 / 0.14 : 1,
          centerX: this.pivot(true), centerY: this.pivot(false) })
        .animation({ duration: 720, curve: Curve.EaseInOut })
      if (this.clue) {
        this.target(this.clue)
      }
      if (this.x >= 0 && this.y >= 0) {
        Stack()
          .width(18).height(18).backgroundColor('#E85836')
          .border({ width: 3, color: Color.White, radius: 9 })
          .position({ x: (100 * this.x) + '%', y: (100 * this.y) + '%' })
          .opacity(this.zoom ? 0 : 1).animation({ duration: 160, delay: this.clue ? 600 : 0 })
          .translate({ x: -9, y: -9 }).hitTestBehavior(HitTestMode.None)
      }
    }
    .width('100%').aspectRatio(this.work.ratio).backgroundColor(GREEN)
    .clip(true).borderRadius(8)
    .onAreaChange((before: Area, after: Area) => {
      this.frameWidth = Number(after.width);
      this.frameHeight = Number(after.height);
    })
    .onClick((event: ClickEvent) => this.handle(event))
  }
}
