import { GREEN, Header, INK, MUTED, Notice, PAPER, RUST, TINT, WaitView } from '../components/Shared';
import { Entry, store } from '../data/ArtStore';
import { Artwork, CLUES, findByWork, findClue } from '../model/Catalog';
import { Attempt } from '../model/Game';

@Component
export struct Wall {
  stack: NavPathStack = new NavPathStack();
  private readonly sections: string[] = ['答题记录', '收藏', '笔记'];
  @State private tab: number = 0;
  @State private history: Attempt[] = [];
  @State private entries: Entry[] = [];
  @State private loading: boolean = true;
  @State private failed: boolean = false;
  @State private message: string = '';
  @State private lanes: number = 1;
  private updating: boolean = false;

  private async refresh(): Promise<void> {
    this.loading = true;
    this.message = '';
    try {
      this.history = await store.history();
      this.entries = await store.entries();
      this.failed = false;
    } catch {
      this.failed = true;
    } finally {
      this.loading = false;
    }
  }

  private async remove(id: number): Promise<void> {
    if (this.updating) {
      return;
    }
    this.updating = true;
    try {
      await store.favorite(id, false);
      await this.refresh();
    } catch {
      this.message = '取消收藏失败，请重试。';
    } finally {
      this.updating = false;
    }
  }

  private visibleEntries(): Entry[] {
    return this.entries.filter((item: Entry) => this.tab === 1 ? item.favorite : item.note.length > 0);
  }

  private emptyText(): string {
    return ['还没有成绩。去展厅完成第一道题吧。', '还没有收藏。揭晓时点「收藏作品」就能把它挂在这里。',
      '还没有笔记。进入揭晓页写下你的发现吧。'][this.tab];
  }

  private time(ms: number): string {
    const date = new Date(ms);
    return date.getFullYear() + '/' + (date.getMonth() + 1) + '/' + date.getDate() +
      '  ' + date.getHours().toString().padStart(2, '0') + ':' + date.getMinutes().toString().padStart(2, '0');
  }

  @Builder
  resultCard(attempt: Attempt) {
    Column({ space: 8 }) {
      Image((findClue(attempt.clueId) ?? CLUES[0]).answer.image)
        .width('100%').aspectRatio(2.15).objectFit(ImageFit.Cover).borderRadius(9)
      Row({ space: 8 }) {
        Text((findClue(attempt.clueId) ?? CLUES[0]).name).fontSize(19).fontWeight(FontWeight.Bold)
          .fontColor(INK).layoutWeight(1)
        Text(attempt.score + ' 分').fontColor(RUST).fontSize(19).fontWeight(FontWeight.Bold)
      }.width('100%')
      Text(this.time(attempt.updated) + '    ·    提示 ' + attempt.hints + ' 次    ·    回看 ›')
        .fontColor(MUTED).fontSize(14).width('100%')
    }.width('100%').padding(13).backgroundColor(Color.White).borderRadius(16)
    .onClick(() => this.stack.pushPathByName('Reveal', attempt.id))
  }

  @Builder
  workCard(entry: Entry, work: Artwork) {
    Column({ space: 9 }) {
      Image(work.image).width('100%').aspectRatio(work.ratio).objectFit(ImageFit.Contain).borderRadius(9)
        .onClick(() => this.stack.pushPathByName('Work', entry.workId))
      Text(work.title).fontSize(19).fontWeight(FontWeight.Bold).fontColor(INK).width('100%')
      if (entry.note.length > 0) {
        Text(entry.note).fontSize(16).fontColor(MUTED).lineHeight(24).width('100%')
      }
      Row() {
        Button(this.tab === 1 ? '查看作品' : '编辑笔记')
          .fontColor(GREEN).backgroundColor(TINT).fontSize(15)
          .onClick(() => this.stack.pushPathByName('Work', entry.workId))
        Blank()
        if (this.tab === 1) {
          Button('取消收藏').fontColor(RUST).backgroundColor(Color.White).fontSize(15)
            .onClick(() => this.remove(entry.workId))
        }
      }.width('100%')
    }.width('100%').padding(13).backgroundColor(Color.White).borderRadius(16)
  }

  build() {
    NavDestination() {
      Column({ space: 12 }) {
        Header({ stack: this.stack, label: $r('app.string.wall') })
        Row({ space: 6 }) {
          ForEach(this.sections, (section: string, index: number) => {
            Button(section).layoutWeight(1).fontSize(15)
              .fontColor(this.tab === index ? Color.White : GREEN)
              .backgroundColor(this.tab === index ? GREEN : TINT)
              .onClick(() => {
                this.tab = index;
                this.message = '';
              })
          }, (section: string) => section)
        }.width('100%').padding({ left: 18, right: 18 })
        if (this.message) {
          Text(this.message).fontColor(RUST)
        }
        if (this.loading) {
          WaitView()
        } else if (this.failed) {
          Notice({ message: '无法加载展墙。', onAction: () => this.refresh() })
        } else if (this.tab === 0 ? !this.history.length : !this.visibleEntries().length) {
          Notice({ message: this.emptyText(), action: '回到展厅', onAction: () => this.stack.pop() })
        } else {
          List({ space: 14 }) {
            if (this.tab === 0) {
              ForEach(this.history, (attempt: Attempt) => {
                ListItem() {
                  this.resultCard(attempt)
                }
              }, (attempt: Attempt) => 'record' + attempt.id)
            } else {
              ForEach(this.visibleEntries(), (entry: Entry) => {
                ListItem() {
                  this.workCard(entry, (findByWork(entry.workId) ?? CLUES[0]).answer)
                }
              }, (entry: Entry) => this.tab + '-' + entry.workId)
            }
          }.lanes(this.lanes, 14).layoutWeight(1).width('100%').padding({ left: 18, right: 18, bottom: 18 })
        }
      }.width('100%').height('100%').backgroundColor(PAPER)
      .onAreaChange((before: Area, after: Area) => {
        const width = Number(after.width);
        this.lanes = width >= 1050 ? 3 : (width >= 720 ? 2 : 1);
      })
    }.hideTitleBar(true).onShown(() => this.refresh())
  }
}
