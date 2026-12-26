import { store } from '../data/ArtStore';
import { countCharacters, NOTE_LIMIT } from '../model/Game';
import { GREEN, INK, MUTED, Notice, PAPER, RUST, TINT, WaitView } from './Shared';

// 观画笔记随作品保存。从成绩、图鉴或展墙进入时读写的是同一条数据。
// 收藏点击后立即保存，笔记则允许反复编辑后再显式保存。
@Component
export struct Notebook {
  workId: number = 0;
  // dirty 双向关联到详情页，供返回、跳题和回展厅共用离开确认。
  @Link dirty: boolean;
  @State private favorite: boolean = false;
  // saved 表示最近一次读取或写入成功的内容，draft 保留输入框中的临时文字。
  // 分开存放可以判断修改是否已经撤销，也能在写库失败后继续编辑。
  @State private saved: string = '';
  @State private draft: string = '';
  @State private loading: boolean = true;
  @State private failed: boolean = false;
  // 收藏与笔记共用写入锁，避免响应返回前再次切换同一状态。
  @State private saving: boolean = false;
  @State private feedback: string = '';

  // 组件随作品详情创建，此时父页已经确定馆藏编号。
  aboutToAppear(): void {
    this.load();
  }

  // 首次打开没有记录属于正常情况，应显示未收藏和空白笔记。
  private async load(): Promise<void> {
    this.loading = true;
    try {
      const rows = await store.entries(this.workId);
      this.favorite = rows.length > 0 && rows[0].favorite;
      // 以入库内容作为编辑基线，刚进入页面不出现离开确认。
      this.saved = rows.length > 0 ? rows[0].note : '';
      this.draft = this.saved;
      this.dirty = false;
      this.failed = false;
    } catch {
      // 读取失败不能直接当作无笔记，否则用户可能覆盖已有内容。
      this.failed = true;
    } finally {
      this.loading = false;
    }
  }

  // 先更新数据库再切换图标。写入失败时，仍显示上次确认过的收藏状态。
  private async toggle(): Promise<void> {
    // 与外层禁用配合，拦住界面重绘前已排队的重复点击。
    if (this.saving) {
      return;
    }
    this.saving = true;
    try {
      // 收藏只修改对应字段，输入框里未提交的文字不随收藏操作写入。
      await store.favorite(this.workId, !this.favorite);
      this.favorite = !this.favorite;
      this.feedback = this.favorite ? '已加入个人展墙' : '已取消收藏';
    } catch {
      this.feedback = '收藏未更新，请重试。';
    } finally {
      // 无论成功或失败，都要恢复按钮以便用户重试。
      this.saving = false;
    }
  }

  // 保存条件与存储层一致，忽略首尾空白，内容应有变化且不超过 120 个码点。
  private canSave(): boolean {
    const value = this.draft.trim();
    return value.length > 0 && value !== this.saved && countCharacters(value) <= NOTE_LIMIT;
  }

  // 保存和删除共用一次写入流程，仅在确认删除后允许写入空串。
  private async updateNote(remove: boolean): Promise<void> {
    if (this.saving || (!remove && !this.canSave())) {
      return;
    }
    // 提交前固定本次内容，保存成功后以此更新显示和比较基线。
    const content = remove ? '' : this.draft.trim();
    this.saving = true;
    try {
      // 等待期间禁用编辑区，防止新输入的文字被旧请求的结果覆盖。
      await store.note(this.workId, content);
      this.saved = content;
      // 用去掉首尾空白的入库值覆盖输入框，保证重新打开时显示一致。
      this.draft = content;
      // 写库成功才取消离开提示。失败时保留草稿和未保存状态。
      this.dirty = false;
      this.feedback = remove ? '笔记已删除' : '笔记已保存到展墙';
    } catch {
      this.feedback = '笔记未更新，请重试。';
    } finally {
      this.saving = false;
    }
  }

  // 删除会同时清空已保存内容和当前编辑内容，需要明确告知两者的影响。
  // 取消删除不提交任何变更，也不改变收藏状态。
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
      // 首次读库、失败重试和正常编辑互斥，避免在旧值加载完成前输入。
      if (this.loading) {
        WaitView()
      } else if (this.failed) {
        Notice({ message: '无法读取收藏和笔记。', onAction: () => this.load() })
      } else {
        // 进入同一作品的不同来源共用这里的收藏按钮。
        Row({ space: 8 }) {
          Text('观画笔记').fontColor(INK).fontSize(18).fontWeight(FontWeight.Bold).layoutWeight(1)
          Button(this.favorite ? '★  已收藏' : '☆  收藏作品')
            .fontColor(this.favorite ? Color.White : GREEN).backgroundColor(this.favorite ? GREEN : TINT)
            .fontSize(15).height(40).onClick(() => this.toggle())
        }.width('100%')
        // 输入框保留原始文本，比较时才去掉两端的空白。
        TextArea({ text: this.draft, placeholder: '我还发现了……' })
          .height(110).width('100%').fontSize(16).fontColor(INK).backgroundColor(Color.White)
          .onChange((value: string) => {
            this.draft = value;
            // 内容改回上次保存值时，离开页面无需再次确认。
            this.dirty = value.trim() !== this.saved;
            // 用户重新编辑后移除旧的成功提示，避免误认为新修改也已保存。
            this.feedback = '';
          })
        // 显示实际会写入的字数。超限时保留文本并变色，让用户自行删减。
        Row({ space: 10 }) {
          Text(countCharacters(this.draft.trim()) + ' / ' + NOTE_LIMIT)
            .fontColor(countCharacters(this.draft.trim()) > NOTE_LIMIT ? RUST : MUTED).fontSize(14)
          Blank()
          // 只有库里已有笔记时才提供删除入口。
          if (this.saved.length > 0) {
            Button('删除').fontSize(15).fontColor(RUST).backgroundColor(PAPER)
              .onClick(() => this.confirmDelete())
          }
          // 保存按钮与写入方法复用 canSave，保证界面和提交校验一致。
          Button('保存笔记').fontSize(15).backgroundColor(GREEN).enabled(this.canSave())
            .onClick(() => this.updateNote(false))
        }.width('100%')
        // 操作反馈优先于编辑提醒。再次输入会清除反馈并恢复实时提醒。
        if (this.feedback.length > 0) {
          Text(this.feedback).fontSize(14).fontColor(GREEN)
        } else if (this.draft !== this.saved) {
          // 清空输入框不等于删除，提示用户通过删除按钮确认。
          Text(this.draft.trim().length ? '有未保存的修改，离开前请保存。' : '笔记不能为空。')
            .fontSize(14).fontColor(RUST)
        }
      }
    // 在组件外层统一控制交互，覆盖收藏、输入和删除三个入口。
    }.enabled(!this.saving).width('100%').alignItems(HorizontalAlign.Start)
  }
}
