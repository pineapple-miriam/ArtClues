import { Artwork, Clue, CLUES } from '../model/Catalog';
import { cropFor, inTarget } from '../model/Game';
import { GOLD, GREEN } from './Shared';

// 展厅缩略图和答题局部共用这一组件。用原图取景，不为每档提示另存文件。
// 视窗比例由使用位置决定，同一线索在不同宽度下仍能对准目标。
@Component
export struct DetailCrop {
  clue: Clue = CLUES[0];
  // 父页修改提示次数时重新计算取景框，保留同一个图片组件以便平滑过渡。
  @Prop hints: number = 0;
  ratio: number = 1.75;

  build() {
    Stack() {
      // 按视窗的宽高分别反向放大，抵消 Fill 拉伸，缩放中心由裁剪起点反推。
      Image(this.clue.answer.image)
        .width('100%').height('100%').objectFit(ImageFit.Fill)
        // cropFor 返回取景范围占原图的分数，倒数就是需要施加的放大倍数。
        .scale({
          x: 1 / cropFor(this.clue, this.hints, this.ratio).width,
          y: 1 / cropFor(this.clue, this.hints, this.ratio).height,
          centerX: this.pivot(true), centerY: this.pivot(false)
        })
        // 扩大视野时缓慢缩小原图，帮助用户跟住上一档看见的纹理。
        .animation({ duration: 360, curve: Curve.EaseOut })
    }
    // 只显示视窗边界以内的内容，防止相邻组件露出原图其余部分。
    .width('100%').aspectRatio(this.ratio).clip(true).borderRadius(12)
  }

  // 从左边界到裁剪起点的距离，除以该方向可移动的总长度，得到缩放支点。
  // 横纵方向分别计算，靠近边缘的取景框也能贴合画面。
  private pivot(horizontal: boolean): string {
    const crop = cropFor(this.clue, this.hints, this.ratio);
    const fraction = horizontal ? crop.left / (1 - crop.width) : crop.top / (1 - crop.height);
    return (fraction * 100) + '%';
  }
}

// 整图复用在答题、揭晓和图鉴中，父页通过参数控制是否显示答案和用户标记。
// 答题页只接收落点回调，揭晓页只在用户命中答案区时展开解说。
@Component
export struct Painting {
  @Prop work: Artwork = CLUES[0].answer;
  @Prop x: number = -1;
  @Prop y: number = -1;
  // 省略 clue 时不绘制金圈，图鉴预览也不会泄露线索位置。
  clue?: Clue;
  @Prop zoom: boolean = false;
  // uri 仅用于替换底图，标记与答案始终按题库画幅计算。
  @Prop uri: string = '';
  onBroken: () => void = () => {};
  onMark: (x: number, y: number) => void = () => {};
  onDiscover: () => void = () => {};
  // 真实显示宽高只参与坐标换算，尺寸改变本身不触发落点更新。
  private frameWidth: number = 0;
  private frameHeight: number = 0;

  // 点击位置以画框为参照，不能直接使用含导航栏和滚动偏移的屏幕坐标。
  private handle(event: ClickEvent): void {
    // 放大状态及首次测量完成前不接收定位，防止误触或除以零。
    if (this.zoom || this.frameWidth <= 0 || this.frameHeight <= 0) {
      return;
    }
    // 转换为相对位置后再回传，关系库无需保存屏幕尺寸。
    const x = event.x / this.frameWidth;
    const y = event.y / this.frameHeight;
    if (x < 0 || y < 0 || x > 1 || y > 1) {
      return;
    }
    // 图鉴没有提供 onMark，默认空回调让预览保持只读。
    if (!this.clue) {
      this.onMark(x, y);
    // 解说热区与计分共用 inTarget，椭圆外接矩形的四角不能触发解说。
    } else if (inTarget(this.clue, x, y)) {
      this.onDiscover();
    }
  }

  // Ellipse 使用外接框的宽高和左上角。半径乘二得到直径，再换为百分比。
  @Builder
  target(clue: Clue) {
    Ellipse()
      .width((200 * clue.radiusX) + '%').height((200 * clue.radiusY) + '%')
      .fill('#33FFD477').stroke(GOLD).strokeWidth(3)
      .position({ x: (100 * (clue.centerX - clue.radiusX)) + '%', y: (100 * (clue.centerY - clue.radiusY)) + '%' })
      // 开始揭晓时先让画面缩回，接近结束时再显出答案范围。
      .opacity(this.zoom ? 0 : 1).animation({ duration: 160, delay: 600 })
      // 覆盖层只绘图，点击交给外面的画框统一处理。
      .hitTestBehavior(HitTestMode.None)
  }

  // 揭晓时视窗与整幅画的比例相同，横纵取景占比相等。
  // 无题目信息时使用画面中心，图鉴直接显示整幅画。
  private pivot(horizontal: boolean): string {
    if (!this.clue) {
      return '50%';
    }
    const crop = cropFor(this.clue, 0, this.work.ratio);
    return ((horizontal ? crop.left : crop.top) * 100 / (1 - crop.height)) + '%';
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      // 下载图无法解码时通知父页清空 URI，再显示包内作品。
      Image(this.uri || this.work.image)
        .width('100%').height('100%').objectFit(ImageFit.Fill)
        .onError(() => { if (this.uri) { this.onBroken(); } })
        // 初始放大倍数对应 cropFor 中未使用提示的 14% 视野。
        .scale({ x: this.zoom ? 1 / 0.14 : 1, y: this.zoom ? 1 / 0.14 : 1,
          centerX: this.pivot(true), centerY: this.pivot(false) })
        .animation({ duration: 720, curve: Curve.EaseInOut })
      if (this.clue) {
        this.target(this.clue)
      }
      // 负值表示尚未标记或选错原画，不能在正确作品上显示另一幅画的坐标。
      if (this.x >= 0 && this.y >= 0) {
        Stack()
          .width(18).height(18).backgroundColor('#E85836')
          .border({ width: 3, color: Color.White, radius: 9 })
          .position({ x: (100 * this.x) + '%', y: (100 * this.y) + '%' })
          .opacity(this.zoom ? 0 : 1).animation({ duration: 160, delay: this.clue ? 600 : 0 })
          // 标记直径为 18 vp，向左上各偏移半径，让圆心对准指尖。
          .translate({ x: -9, y: -9 }).hitTestBehavior(HitTestMode.None)
      }
    }
    // 外层按作品比例布局，图片和覆盖层共用同一个坐标系。
    .width('100%').aspectRatio(this.work.ratio).backgroundColor(GREEN)
    .clip(true).borderRadius(8)
    // 旋转或窗口宽度变化后更新量测结果，不改写已保存的相对坐标。
    .onAreaChange((before: Area, after: Area) => {
      this.frameWidth = Number(after.width);
      this.frameHeight = Number(after.height);
    })
    .onClick((event: ClickEvent) => this.handle(event))
  }
}
