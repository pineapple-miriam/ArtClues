import { common } from '@kit.AbilityKit';
import { saveToAlbum } from '../data/Album';
import { Painting } from '../components/Painting';
import { Notebook } from '../components/Notebook';
import { MuseumCaption } from '../components/MuseumCaption';
import { GREEN, Header, INK, MUTED, Notice, PAPER, RUST, TINT, WaitView } from '../components/Shared';
import { store } from '../data/ArtStore';
import { Clue, CLUES, findByWork, findClue } from '../model/Catalog';
import { Attempt, blankAttempt, pointsFor } from '../model/Game';

// 交卷揭晓、历史回看、展墙作品与馆藏预览复用同一详情布局。
// 进入方式决定是否读取某一局的成绩，以及是否显示线索与讲解。
@Component
export struct Reveal {
  stack: NavPathStack = new NavPathStack();
  // recordId 指向一局作答，workId 指向一幅馆藏。两者都是数字，不能混用。
  recordId: number = 0;
  workId: number = 0;
  // 仅从图鉴进入时开启纯预览，避免在未答题时意外看到答案区域。
  previewOnly: boolean = false;
  // 没有局次时保留空作答，只有读到真实成绩后才渲染分数区。
  @State private attempt: Attempt = blankAttempt('');
  @State private clue: Clue = CLUES[0];
  @State private loading: boolean = true;
  @State private failed: boolean = false;
  // zoom 控制由线索局部退回完整画幅，expanded 控制文字解说。
  @State private zoom: boolean = true;
  @State private expanded: boolean = false;
  // 资料组件更新图片 URI，画面和相册导出共同读取此值。
  @State private artworkUri: string = '';
  @State private exporting: boolean = false;
  @State private exportStatus: string = '';
  // 笔记组件通过 @Link 报告是否仍有未保存的文字。
  @State private dirty: boolean = false;
  // 页面显示与数据读取是两个独立事件，计时器需在二者都就绪后启动。
  private timer: number = -1;
  private visible: boolean = false;

  // 首次进入加载路由对应的作品。之后重试仍使用原来的标识。
  aboutToAppear(): void {
    this.load();
  }

  // 重置错误状态和取景方式，图鉴直接显示完整原画。
  private async load(): Promise<void> {
    this.loading = true;
    this.failed = false;
    this.zoom = !this.previewOnly;
    try {
      // 历史记录保存的是关卡编号，先还原当时的作答才能找到正确作品。
      if (this.recordId > 0) {
        this.attempt = await store.record(this.recordId);
      }
      // 从收藏或笔记进入时只按作品查题，不借用用户最近一次的答题结果。
      const clue = this.recordId > 0 ? findClue(this.attempt.clueId) : findByWork(this.workId);
      // 若题库已移除该项，显示加载失败，避免以默认题目解释旧成绩。
      if (!clue) {
        throw new Error('作品不在当前展览中');
      }
      this.clue = clue;
    } catch {
      this.failed = true;
    } finally {
      this.loading = false;
      // 此处处理先显示页面后读完数据的情况，反向次序交由 onShown 处理。
      this.startZoom();
    }
  }

  // 只有可见且加载成功的页面才触发动画。
  // 用 timer 防止加载结束和页面显示两个回调同时创建计时器。
  private startZoom(): void {
    if (!this.visible || this.loading || this.failed || !this.zoom || this.timer !== -1) {
      return;
    }
    // 先停留在初始线索，再切换缩放状态，具体过渡时长由 Painting 控制。
    this.timer = setTimeout(() => {
      this.zoom = false;
      this.timer = -1;
    }, 360);
  }

  // 所有会丢弃编辑内容的操作统一从这里离开。
  // 将目标导航动作作为回调传入，弹窗确认后才执行，取消时保留原输入。
  private leave(action: () => void): void {
    if (!this.dirty) {
      action();
      return;
    }
    // 有未保存内容时明确让用户选择，避免将半成品笔记直接写入数据库。
    this.getUIContext().showAlertDialog({
      title: $r('app.string.discard_title'),
      message: $r('app.string.discard_body'),
      primaryButton: { value: $r('app.string.keep_editing'), action: () => {} },
      secondaryButton: { value: $r('app.string.discard'), fontColor: RUST, action: action }
    });
  }

  // 普通返回只弹出当前详情，保留上一层的筛选或展墙标签。
  private back(): void {
    this.leave(() => { this.stack.pop(); });
  }

  // 连续答题以当前关卡在完整题库中的顺序为准，最后一题之后回到首题。
  private next(): void {
    const index = CLUES.findIndex((item: Clue) => item.id === this.clue.id);
    // 用下一题替换详情，可以反复挑战而不在栈中累积历史页面。
    this.leave(() => this.stack.replacePathByName('Play', CLUES[(index + 1) % CLUES.length].id));
  }

  // 用户点选的位置只属于当时那幅画，选错图时不能把坐标叠加到正确作品上。
  private matched(): boolean {
    return this.attempt.choice === this.clue.answer.id;
  }

  // SaveButton 回调同时携带用户动作与系统授权结果。
  // 一次保存进行中忽略重复操作，避免为同一张图连续创建相册条目。
  private async exportImage(result: SaveButtonOnClickResult): Promise<void> {
    if (this.exporting) {
      return;
    }
    // 只有明确成功才可调用相册接口。取消或拒绝时提示用户并留在当前页。
    if (result !== SaveButtonOnClickResult.SUCCESS) {
      this.exportStatus = '操作已取消或未获得授权，图片未保存。';
      return;
    }
    this.exporting = true;
    // 显示写入中的状态，区分用户授权成功和文件实际保存成功。
    this.exportStatus = '正在保存原画…';
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      // 导出底图文件，无需截取含有判定圈、按钮和笔记的整页画面。
      await saveToAlbum(context, this.clue.answer, this.artworkUri);
      this.exportStatus = '原画已保存，可前往系统相册查看。';
    } catch {
      // 写入异常由本页反馈，用户可以刷新图片后再保存，已提交成绩不受影响。
      this.exportStatus = '保存失败，请检查可用空间或刷新图片后重试。';
    } finally {
      // 释放操作锁，后续点击仍由系统控件重新返回授权结果。
      this.exporting = false;
    }
  }

  // 结果文案分别指出原图选错或落点偏离，方便重玩时有针对性地观察。
  private verdict(): string {
    if (!this.matched()) {
      return '原画选错了';
    }
    // 用定位分判断是否命中，不能用总分是否为 100 来判断。提示也会影响总分。
    return pointsFor(this.clue, this.attempt).position > 0 ? '找到线索了！' : '画选对了，落点偏了一点';
  }

  // 总分使用该局已保存的值，分项依据相同的题目与作答调用统一规则计算。
  @Builder
  score() {
    Row({ space: 14 }) {
      Text(this.attempt.score + ' 分').fontColor(GREEN).fontSize(28).fontWeight(FontWeight.Bold)
      Column({ space: 5 }) {
        Text(this.verdict()).fontColor(INK).fontSize(18).fontWeight(FontWeight.Bold)
        // 单列提示代价，解释为什么选画和落点都正确却没有拿到满分。
        Text('选画 +' + pointsFor(this.clue, this.attempt).picture +
          '   定位 +' + pointsFor(this.clue, this.attempt).position +
          '   提示 −' + pointsFor(this.clue, this.attempt).penalty)
          .fontColor(MUTED).fontSize(14)
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
    }.padding(14).backgroundColor(TINT).borderRadius(14).width('100%')
  }

  // 正确作品始终取自题库。选错画时显示正确区域，不展示错误图上的橙点。
  @Builder
  artwork() {
    Column({ space: 12 }) {
      // 只有从答题或历史进入才显示分数，从图鉴或展墙看作品时不生成新成绩。
      if (this.recordId > 0) {
        this.score()
      }
      // 预览模式省略 clue，画框就不会绘制答案椭圆或响应解说热区。
      Painting({
        work: this.clue.answer, clue: this.previewOnly ? undefined : this.clue, zoom: this.zoom, uri: this.artworkUri,
        // 网络图片解码失败后清空共享路径，显示和保存均退回内置资源。
        onBroken: () => { this.artworkUri = ''; },
        x: this.matched() ? this.attempt.x : -1, y: this.matched() ? this.attempt.y : -1,
        // 点击画中目标区和点击下方标题都能切换同一段解说。
        onDiscover: () => { this.expanded = !this.expanded; }
      })
      // 预览时连同题名、线索提示一并隐藏，保留作品自身的题名与资料。
      if (!this.previewOnly) {
        Text(this.matched() ? '橙点是你的落点，金圈是线索区域' : '金圈标出了线索区域')
          .fontColor(MUTED).fontSize(14)
        // 为不便精确点击小目标的用户保留下方文字入口。
        Column({ space: 8 }) {
          Text((this.expanded ? '−   ' : '＋   ') + this.clue.name + '   ·   ' +
            (this.expanded ? '收起解说' : '点金圈或这里看解说'))
            .fontColor(GREEN).fontWeight(FontWeight.Medium).fontSize(16).width('100%')
          // 解说对应画中的具体物体，展开后可与原画对照阅读。
          if (this.expanded) {
            Text(this.clue.discovery).fontColor(INK).lineHeight(25).fontSize(16)
          }
        }.width('100%').padding(14).borderRadius(12).backgroundColor(Color.White)
        .onClick(() => { this.expanded = !this.expanded; })
      }
    }.width('100%')
  }

  // 作品的中文信息来自离线目录，网络组件只负责补充馆方原始资料和图像。
  @Builder
  details() {
    Column({ space: 10 }) {
      Text(this.clue.answer.title).fontSize(24).fontWeight(FontWeight.Bold).fontColor(INK)
      Text(this.clue.answer.artist + '   ·   ' + this.clue.answer.date).fontSize(16).fontColor(RUST)
      // 父页通过 $artworkUri 接收新图，无需把网络响应放入导航参数。
      MuseumCaption({ work: this.clue.answer, uri: $artworkUri })
      // 使用系统安全控件触发临时授权，将授权结果交给 exportImage 检查后再写相册。
      SaveButton({ icon: SaveIconStyle.LINES, text: SaveDescription.SAVE_TO_GALLERY, buttonType: ButtonType.Capsule })
        .backgroundColor(GREEN).fontColor(Color.White).fontSize(15).height(42)
        .onClick((event: ClickEvent, result: SaveButtonOnClickResult) => {
          this.exportImage(result);
        })
      // 状态紧邻保存入口，失败时仍可继续浏览和记录笔记。
      if (this.exportStatus) {
        Text(this.exportStatus).fontSize(14).fontColor(MUTED)
      }
      Divider().margin({ top: 6, bottom: 6 })
      // 笔记按当前正确作品归档，不随本局答题编号变化。
      Notebook({ workId: this.clue.answer.id, dirty: $dirty })
      // 直接交卷后栈内只有详情页，才提供下一题和前往展墙的快捷入口。
      // 从图鉴或展墙进入时保留原列表作为返回目标，避免反复压入相同页面。
      if (this.stack.size() === 1) {
        Button(this.clue.id === CLUES[CLUES.length - 1].id ? '从第一题再看一遍' : '下一道线索  ›')
          .width('100%').height(46).backgroundColor(GREEN).onClick(() => this.next())
        Button('查看个人展墙').width('100%').height(46).fontColor(GREEN).backgroundColor(TINT)
          .onClick(() => this.leave(() => this.stack.replacePathByName('Wall', 0)))
      }
      // 回展厅需要清除所有子页面，也要先检查未保存的编辑内容。
      Button($r('app.string.to_gallery')).width('100%').height(46).fontColor(GREEN).backgroundColor(TINT)
        .onClick(() => this.leave(() => this.stack.clear()))
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  // 所有入口共用加载、异常和正常展示三种分支。
  build() {
    NavDestination() {
      Column() {
        // 局次详情和纯作品详情共用标题栏，返回操作都要经过笔记保护。
        Header({ stack: this.stack, label: this.recordId > 0 ? $r('app.string.reveal') : $r('app.string.artwork'),
          onBack: () => this.back() })
        if (this.loading) {
          WaitView()
        } else if (this.failed) {
          // 重试只重新读取当前作品或记录，不触发再次交卷。
          Notice({ message: '未能读取作品或成绩。', onAction: () => this.load() })
        } else {
          Scroll() {
            // 栅格在 720 vp 处分档。窄屏上下阅读，宽档为原画与资料分配 7 比 5 的空间。
            GridRow({ gutter: { x: 24, y: 22 }, breakpoints: {
              value: ['720vp'], reference: BreakpointsReference.ComponentSize
            } }) {
              // 原画区域包含成绩、画面和解说，使判定结果与视觉证据靠近。
              GridCol({ span: { xs: 12, sm: 7 } }) {
                this.artwork()
              }
              // 作者、联网状态、相册操作和笔记集中于资料区。
              GridCol({ span: { xs: 12, sm: 5 } }) {
                this.details()
              }
            }
            .width('100%').constraintSize({ maxWidth: 1180 }).padding({ left: 18, right: 18, top: 6, bottom: 32 })
          }.width('100%').layoutWeight(1).align(Alignment.Top)
        }
      }.width('100%').height('100%').backgroundColor(PAPER)
    }.hideTitleBar(true)
    // 系统返回和标题栏走同一套未保存判断，无改动时交给系统正常退栈。
    .onBackPressed(() => {
      if (!this.dirty) {
        return false;
      }
      // 由弹窗接管本次返回时要消费事件，避免系统再弹出一层。
      this.back();
      return true;
    })
    // 如果数据先于页面显示完成加载，在这里补上缩放过渡。
    .onShown(() => {
      this.visible = true;
      this.startZoom();
    })
    // 离开页面时取消尚未执行的定时器，避免隐藏后继续改动缩放状态。
    .onHidden(() => {
      this.visible = false;
      clearTimeout(this.timer);
      this.timer = -1;
    })
  }
}
