import { store } from '../data/ArtStore';
import { countCharacters, NOTE_LIMIT } from '../model/Game';
import { GREEN, INK, MUTED, Notice, PAPER, RUST, TINT, WaitView } from './Shared';

@Component
export struct Notebook {
  workId: number = 0;
  @Link dirty: boolean;
  @State private favorite: boolean = false;
  @State private saved: string = '';
  @State private draft: string = '';
  @State private loading: boolean = true;
  @State private failed: boolean = false;
  @State private saving: boolean = false;
  @State private feedback: string = '';

  aboutToAppear(): void {
    this.load();
  }

  private async load(): Promise<void> {
    this.loading = true;
    try {
      const rows = await store.entries(this.workId);
      this.favorite = rows.length > 0 && rows[0].favorite;
      this.saved = rows.length > 0 ? rows[0].note : '';
      this.draft = this.saved;
      this.dirty = false;
      this.failed = false;
    } catch {
      this.failed = true;
    } finally {
      this.loading = false;
    }
  }

  private async toggle(): Promise<void> {
    if (this.saving) {
      return;
    }
    this.saving = true;
    try {
      await store.favorite(this.workId, !this.favorite);
      this.favorite = !this.favorite;
      this.feedback = this.favorite ? '已加入个人展墙' : '已取消收藏';
    } catch {
      this.feedback = '收藏未更新，请重试。';
    } finally {
      this.saving = false;
    }
  }

  private canSave(): boolean {
    const value = this.draft.trim();
    return value.length > 0 && value !== this.saved && countCharacters(value) <= NOTE_LIMIT;
  }

  private async updateNote(remove: boolean): Promise<void> {
    if (this.saving || (!remove && !this.canSave())) {
      return;
    }
    const content = remove ? '' : this.draft.trim();
    this.saving = true;
    try {
      await store.note(this.workId, content);
      this.saved = content;
      this.draft = content;
      this.dirty = false;
      this.feedback = remove ? '笔记已删除' : '笔记已保存到展墙';
    } catch {
      this.feedback = '笔记未更新，请重试。';
    } finally {
      this.saving = false;
    }
  }

  private confirmDelete(): void {
    this.getUIContext().showAlertDialog({
      title: '删除这条笔记？',
      message: '笔记和当前编辑内容都将删除，收藏状态不变。',
      primaryButton: { value: '保留', action: () => {} },
      secondaryButton: { value: '删除', fontColor: RUST, action: () => { this.updateNote(true); } }
    });
  }

  build() {
    Column({ space: 10 }) {
      if (this.loading) {
        WaitView()
      } else if (this.failed) {
        Notice({ message: '无法读取收藏和笔记。', onAction: () => this.load() })
      } else {
        Row({ space: 8 }) {
          Text('观画笔记').fontColor(INK).fontSize(18).fontWeight(FontWeight.Bold).layoutWeight(1)
          Button(this.favorite ? '★  已收藏' : '☆  收藏作品')
            .fontColor(this.favorite ? Color.White : GREEN).backgroundColor(this.favorite ? GREEN : TINT)
            .fontSize(15).height(40).onClick(() => this.toggle())
        }.width('100%')
        TextArea({ text: this.draft, placeholder: '我还发现了……' })
          .height(110).width('100%').fontSize(16).fontColor(INK).backgroundColor(Color.White)
          .onChange((value: string) => {
            this.draft = value;
            this.dirty = value.trim() !== this.saved;
            this.feedback = '';
          })
        Row({ space: 10 }) {
          Text(countCharacters(this.draft.trim()) + ' / ' + NOTE_LIMIT)
            .fontColor(countCharacters(this.draft.trim()) > NOTE_LIMIT ? RUST : MUTED).fontSize(14)
          Blank()
          if (this.saved.length > 0) {
            Button('删除').fontSize(15).fontColor(RUST).backgroundColor(PAPER)
              .onClick(() => this.confirmDelete())
          }
          Button('保存笔记').fontSize(15).backgroundColor(GREEN).enabled(this.canSave())
            .onClick(() => this.updateNote(false))
        }.width('100%')
        if (this.feedback.length > 0) {
          Text(this.feedback).fontSize(14).fontColor(GREEN)
        } else if (this.draft !== this.saved) {
          Text(this.draft.trim().length ? '有未保存的修改，离开前请保存。' : '笔记不能为空。')
            .fontSize(14).fontColor(RUST)
        }
      }
    }.enabled(!this.saving).width('100%').alignItems(HorizontalAlign.Start)
  }
}
