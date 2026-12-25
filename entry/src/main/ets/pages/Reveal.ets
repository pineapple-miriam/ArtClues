import { common } from '@kit.AbilityKit';
import { saveToAlbum } from '../data/Album';
import { Painting } from '../components/Painting';
import { Notebook } from '../components/Notebook';
import { MuseumCaption } from '../components/MuseumCaption';
import { GREEN, Header, INK, MUTED, Notice, PAPER, RUST, TINT, WaitView } from '../components/Shared';
import { store } from '../data/ArtStore';
import { Clue, CLUES, findByWork, findClue } from '../model/Catalog';
import { Attempt, blankAttempt, pointsFor } from '../model/Game';

@Component
export struct Reveal {
  stack: NavPathStack = new NavPathStack();
  recordId: number = 0;
  workId: number = 0;
  previewOnly: boolean = false;
  @State private attempt: Attempt = blankAttempt('');
  @State private clue: Clue = CLUES[0];
  @State private loading: boolean = true;
  @State private failed: boolean = false;
  @State private zoom: boolean = true;
  @State private expanded: boolean = false;
  @State private artworkUri: string = '';
  @State private exporting: boolean = false;
  @State private exportStatus: string = '';
  @State private dirty: boolean = false;
  private timer: number = -1;
  private visible: boolean = false;

  aboutToAppear(): void {
    this.load();
  }

  private async load(): Promise<void> {
    this.loading = true;
    this.failed = false;
    this.zoom = !this.previewOnly;
    try {
      if (this.recordId > 0) {
        this.attempt = await store.record(this.recordId);
      }
      const clue = this.recordId > 0 ? findClue(this.attempt.clueId) : findByWork(this.workId);
      if (!clue) {
        throw new Error('作品不在当前展览中');
      }
      this.clue = clue;
    } catch {
      this.failed = true;
    } finally {
      this.loading = false;
      this.startZoom();
    }
  }

  private startZoom(): void {
    if (!this.visible || this.loading || this.failed || !this.zoom || this.timer !== -1) {
      return;
    }
    this.timer = setTimeout(() => {
      this.zoom = false;
      this.timer = -1;
    }, 360);
  }

  private leave(action: () => void): void {
    if (!this.dirty) {
      action();
      return;
    }
    this.getUIContext().showAlertDialog({
      title: $r('app.string.discard_title'),
      message: $r('app.string.discard_body'),
      primaryButton: { value: $r('app.string.keep_editing'), action: () => {} },
      secondaryButton: { value: $r('app.string.discard'), fontColor: RUST, action: action }
    });
  }

  private back(): void {
    this.leave(() => { this.stack.pop(); });
  }

  private next(): void {
    const index = CLUES.findIndex((item: Clue) => item.id === this.clue.id);
    this.leave(() => this.stack.replacePathByName('Play', CLUES[(index + 1) % CLUES.length].id));
  }

  private matched(): boolean {
    return this.attempt.choice === this.clue.answer.id;
  }

  private async exportImage(result: SaveButtonOnClickResult): Promise<void> {
    if (this.exporting) {
      return;
    }
    if (result !== SaveButtonOnClickResult.SUCCESS) {
      this.exportStatus = '操作已取消或未获得授权，图片未保存。';
      return;
    }
    this.exporting = true;
    this.exportStatus = '正在保存原画…';
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      await saveToAlbum(context, this.clue.answer, this.artworkUri);
      this.exportStatus = '原画已保存，可前往系统相册查看。';
    } catch {
      this.exportStatus = '保存失败，请检查可用空间或刷新图片后重试。';
    } finally {
      this.exporting = false;
    }
  }

  private verdict(): string {
    if (!this.matched()) {
      return '原画选错了';
    }
    return pointsFor(this.clue, this.attempt).position > 0 ? '找到线索了！' : '画选对了，落点偏了一点';
  }

  @Builder
  score() {
    Row({ space: 14 }) {
      Text(this.attempt.score + ' 分').fontColor(GREEN).fontSize(28).fontWeight(FontWeight.Bold)
      Column({ space: 5 }) {
        Text(this.verdict()).fontColor(INK).fontSize(18).fontWeight(FontWeight.Bold)
        Text('选画 +' + pointsFor(this.clue, this.attempt).picture +
          '   定位 +' + pointsFor(this.clue, this.attempt).position +
          '   提示 −' + pointsFor(this.clue, this.attempt).penalty)
          .fontColor(MUTED).fontSize(14)
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
    }.padding(14).backgroundColor(TINT).borderRadius(14).width('100%')
  }

  @Builder
  artwork() {
    Column({ space: 12 }) {
      if (this.recordId > 0) {
        this.score()
      }
      Painting({
        work: this.clue.answer, clue: this.previewOnly ? undefined : this.clue, zoom: this.zoom, uri: this.artworkUri,
        onBroken: () => { this.artworkUri = ''; },
        x: this.matched() ? this.attempt.x : -1, y: this.matched() ? this.attempt.y : -1,
        onDiscover: () => { this.expanded = !this.expanded; }
      })
      if (!this.previewOnly) {
        Text(this.matched() ? '橙点是你的落点，金圈是线索区域' : '金圈标出了线索区域')
          .fontColor(MUTED).fontSize(14)
        Column({ space: 8 }) {
          Text((this.expanded ? '−   ' : '＋   ') + this.clue.name + '   ·   ' +
            (this.expanded ? '收起解说' : '点金圈或这里看解说'))
            .fontColor(GREEN).fontWeight(FontWeight.Medium).fontSize(16).width('100%')
          if (this.expanded) {
            Text(this.clue.discovery).fontColor(INK).lineHeight(25).fontSize(16)
          }
        }.width('100%').padding(14).borderRadius(12).backgroundColor(Color.White)
        .onClick(() => { this.expanded = !this.expanded; })
      }
    }.width('100%')
  }

  @Builder
  details() {
    Column({ space: 10 }) {
      Text(this.clue.answer.title).fontSize(24).fontWeight(FontWeight.Bold).fontColor(INK)
      Text(this.clue.answer.artist + '   ·   ' + this.clue.answer.date).fontSize(16).fontColor(RUST)
      MuseumCaption({ work: this.clue.answer, uri: $artworkUri })
      SaveButton({ icon: SaveIconStyle.LINES, text: SaveDescription.SAVE_TO_GALLERY, buttonType: ButtonType.Capsule })
        .backgroundColor(GREEN).fontColor(Color.White).fontSize(15).height(42)
        .onClick((event: ClickEvent, result: SaveButtonOnClickResult) => {
          this.exportImage(result);
        })
      if (this.exportStatus) {
        Text(this.exportStatus).fontSize(14).fontColor(MUTED)
      }
      Divider().margin({ top: 6, bottom: 6 })
      Notebook({ workId: this.clue.answer.id, dirty: $dirty })
      if (this.stack.size() === 1) {
        Button(this.clue.id === CLUES[CLUES.length - 1].id ? '从第一题再看一遍' : '下一道线索  ›')
          .width('100%').height(46).backgroundColor(GREEN).onClick(() => this.next())
        Button('查看个人展墙').width('100%').height(46).fontColor(GREEN).backgroundColor(TINT)
          .onClick(() => this.leave(() => this.stack.replacePathByName('Wall', 0)))
      }
      Button($r('app.string.to_gallery')).width('100%').height(46).fontColor(GREEN).backgroundColor(TINT)
        .onClick(() => this.leave(() => this.stack.clear()))
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  build() {
    NavDestination() {
      Column() {
        Header({ stack: this.stack, label: this.recordId > 0 ? $r('app.string.reveal') : $r('app.string.artwork'),
          onBack: () => this.back() })
        if (this.loading) {
          WaitView()
        } else if (this.failed) {
          Notice({ message: '未能读取作品或成绩。', onAction: () => this.load() })
        } else {
          Scroll() {
            GridRow({ gutter: { x: 24, y: 22 }, breakpoints: {
              value: ['720vp'], reference: BreakpointsReference.ComponentSize
            } }) {
              GridCol({ span: { xs: 12, sm: 7 } }) {
                this.artwork()
              }
              GridCol({ span: { xs: 12, sm: 5 } }) {
                this.details()
              }
            }
            .width('100%').constraintSize({ maxWidth: 1180 }).padding({ left: 18, right: 18, top: 6, bottom: 32 })
          }.width('100%').layoutWeight(1).align(Alignment.Top)
        }
      }.width('100%').height('100%').backgroundColor(PAPER)
    }.hideTitleBar(true)
    .onBackPressed(() => {
      if (!this.dirty) {
        return false;
      }
      this.back();
      return true;
    })
    .onShown(() => {
      this.visible = true;
      this.startZoom();
    })
    .onHidden(() => {
      this.visible = false;
      clearTimeout(this.timer);
      this.timer = -1;
    })
  }
}
