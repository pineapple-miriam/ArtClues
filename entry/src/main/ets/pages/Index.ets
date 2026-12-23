@Entry
@Component
struct Index {
  build() {
    Column({ space: 16 }) {
      Image($r('app.media.app_icon')).width(96).height(96)
      Text($r('app.string.app_name')).fontSize(28).fontColor('#FFEACA')
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .backgroundColor($r('app.color.launch_background'))
  }
}
