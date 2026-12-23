import { DetailCrop, Painting } from '../components/Painting';
import { GREEN, Header, INK, MUTED, Notice, PAPER, RUST, TINT, WaitView } from '../components/Shared';
import { store } from '../data/ArtStore';
import { Artwork, Clue, CLUES } from '../model/Catalog';
import { Attempt, blankAttempt, canSubmit, choose } from '../model/Game';

@Component
export struct Play {
  stack: NavPathStack = new NavPathStack();
  clue: Clue = CLUES[0];
  @State private draft: Attempt = blankAttempt('');
  @State private loading: boolean = true;
  @State private submitting: boolean = false;
  @State private warning: string = '';
  private change: number = 0;

  aboutToAppear(): void {
    this.load();
  }

  private async load(): Promise<void> {
    this.loading = true;
    try {
      this.draft = await store.resume(this.clue);
      this.warning = '';
    } catch {
      this.warning = '没有读到答题进度，请重新打开这道题。';
    } finally {
      this.loading = false;
    }
  }

  private async persist(): Promise<void> {
    const current = ++this.change;
    try {
      await store.save(this.draft);
      if (current === this.change) {
        this.warning = '';
      }
    } catch {
      if (current === this.change) {
        this.warning = '这次改动尚未保存，点此重试。';
      }
    }
  }

  private async submit(): Promise<void> {
    if (this.submitting || !canSubmit(this.clue, this.draft)) {
      return;
    }
    this.submitting = true;
    try {
      await store.save(this.draft, this.clue);
      if (this.stack.getAllPathName().pop() === 'Play') {
        this.stack.replacePathByName('Reveal', this.draft.id);
      }
    } catch {
      this.warning = '提交失败，落点已保留，请再次提交。';
      this.submitting = false;
    }
  }

  private selected(): Artwork {
    return this.clue.choices.find((work: Artwork) => work.id === this.draft.choice) ?? this.clue.choices[0];
  }

  @Builder
  clues() {
    Column({ space: 12 }) {
      Text(this.clue.question).fontColor(INK).fontSize(23).fontWeight(FontWeight.Bold).width('100%')
      DetailCrop({ clue: this.clue, hints: this.draft.hints })
      Row({ space: 8 }) {
        Text('提示 ' + this.draft.hints + ' / 2').fontColor(MUTED).fontSize(14)
        Blank()
        Button(this.draft.hints < 2 ? '扩大范围  −10 分' : '已展开全部提示')
          .height(38).fontSize(14).fontColor(GREEN).backgroundColor(TINT)
          .enabled(this.draft.hints < 2)
          .onClick(() => {
            if (this.draft.hints < 2) {
              this.draft.hints++;
              this.persist();
            }
          })
      }.width('100%')
      Text('01   选择原画   +60').fontColor(GREEN).fontWeight(FontWeight.Medium).width('100%')
      Row({ space: 8 }) {
        ForEach(this.clue.choices, (work: Artwork, index: number) => {
          Column({ space: 5 }) {
            Image(work.image).width('100%').aspectRatio(1.35).objectFit(ImageFit.Contain).borderRadius(4)
            Text(['A', 'B', 'C'][index] + (this.draft.choice === work.id ? '  ✓' : ''))
              .fontSize(14).fontWeight(FontWeight.Bold)
              .fontColor(this.draft.choice === work.id ? Color.White : MUTED)
          }
          .layoutWeight(1).padding(5).borderRadius(10)
          .backgroundColor(this.draft.choice === work.id ? GREEN : Color.White)
          .onClick(() => {
            choose(this.draft, work);
            this.persist();
          })
        }, (work: Artwork) => work.id.toString())
      }.width('100%')
    }.width('100%')
  }

  @Builder
  location() {
    Column({ space: 12 }) {
      Text('02   在画里点出线索   +40').fontColor(GREEN).fontWeight(FontWeight.Medium).width('100%')
      if (this.draft.choice > 0) {
        Painting({
          work: this.selected(), x: this.draft.x, y: this.draft.y,
          onMark: (x: number, y: number) => {
            this.draft.x = x;
            this.draft.y = y;
            this.persist();
          }
        })
        Text(this.draft.x < 0 ? '轻点画面放置标记' : '再点一次可以移动标记，换画会清除标记')
          .fontColor(MUTED).fontSize(14).width('100%')
      } else {
        Text('先从三幅作品中选一幅').fontSize(16).fontColor(MUTED)
          .width('100%').aspectRatio(1.6).textAlign(TextAlign.Center).backgroundColor(TINT).borderRadius(12)
      }
      if (this.warning) {
        Text(this.warning).fontSize(14).fontColor(RUST).onClick(() => this.persist())
      }
      Button(this.submitting ? '正在揭晓…' : '提交答案')
        .height(48).width('100%').fontSize(17).backgroundColor(GREEN)
        .enabled(canSubmit(this.clue, this.draft) && !this.submitting)
        .onClick(() => this.submit())
    }.width('100%')
  }

  build() {
    NavDestination() {
      Column() {
        Header({ stack: this.stack, label: this.clue.name, locked: this.submitting })
        if (this.loading) {
          WaitView()
        } else if (this.draft.id === 0) {
          Notice({ message: this.warning, onAction: () => this.load() })
        } else {
          Scroll() {
            GridRow({ gutter: { x: 24, y: 20 }, breakpoints: {
              value: ['720vp'], reference: BreakpointsReference.ComponentSize
            } }) {
              GridCol({ span: { xs: 12, sm: 6 } }) {
                this.clues()
              }
              GridCol({ span: { xs: 12, sm: 6 } }) {
                this.location()
              }
            }
            .width('100%').constraintSize({ maxWidth: 1180 }).padding({ left: 18, right: 18, top: 8, bottom: 32 })
            .enabled(!this.submitting)
          }.layoutWeight(1).width('100%').align(Alignment.Top)
        }
      }.width('100%').height('100%').backgroundColor(PAPER)
    }.hideTitleBar(true).onBackPressed(() => this.submitting)
  }
}
