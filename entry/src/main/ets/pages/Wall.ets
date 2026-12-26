import { GREEN, Header, INK, MUTED, Notice, PAPER, RUST, TINT, WaitView } from '../components/Shared';
import { Entry, store } from '../data/ArtStore';
import { Artwork, CLUES, findByWork, findClue } from '../model/Catalog';
import { Attempt } from '../model/Game';

// 个人展墙有两种数据粒度。成绩按局次列出，收藏与笔记按作品归档。
// 同一幅画可以有多次成绩，但在收藏和笔记标签下各只显示一次。
@Component
export struct Wall {
  stack: NavPathStack = new NavPathStack();
  // 标签顺序与下方空状态文案对应，切换标签只过滤已有查询结果。
  private readonly sections: string[] = ['答题记录', '收藏', '笔记'];
  @State private tab: number = 0;
  // 历史包括所有已提交局次，未完成的草稿归首页的继续入口管理。
  @State private history: Attempt[] = [];
  @State private entries: Entry[] = [];
  @State private loading: boolean = true;
  @State private failed: boolean = false;
  // 单次操作失败和整页加载失败分开处理，取消收藏失败时仍能看列表。
  @State private message: string = '';
  @State private lanes: number = 1;
  // updating 只用于阻止同时触发两次取消操作，不参与界面渲染。
  private updating: boolean = false;

  // 初次展示和从详情返回时重新查询，读取用户刚编辑的笔记或收藏。
  // 刷新保留 tab，用户可继续在刚才的列表里浏览。
  private async refresh(): Promise<void> {
    this.loading = true;
    this.message = '';
    try {
      // 历史与展墙条目各查询一次，切换收藏和笔记时不必逐条读取数据库。
      this.history = await store.history();
      this.entries = await store.entries();
      this.failed = false;
    } catch {
      // 读取失败时提供重试，避免让用户误以为已保存的数据被清空。
      this.failed = true;
    } finally {
      this.loading = false;
    }
  }

  // 用作品编号取消收藏，同一条记录中的笔记仍可从笔记标签查看。
  private async remove(id: number): Promise<void> {
    if (this.updating) {
      return;
    }
    this.updating = true;
    try {
      // 写入成功后按数据库实际状态刷新列表，最后一项移除时显示空状态。
      await store.favorite(id, false);
      await this.refresh();
    } catch {
      this.message = '取消收藏失败，请重试。';
    } finally {
      // 无论更新是否成功，都允许用户继续操作其他作品。
      this.updating = false;
    }
  }

  // 两个作品列表可有交集，有笔记的收藏品会同时出现在两处。
  private visibleEntries(): Entry[] {
    return this.entries.filter((item: Entry) => this.tab === 1 ? item.favorite : item.note.length > 0);
  }

  // 根据当前标签说明该去哪里添加第一项内容。
  private emptyText(): string {
    return ['还没有成绩。去展厅完成第一道题吧。', '还没有收藏。揭晓时点「收藏作品」就能把它挂在这里。',
      '还没有笔记。进入揭晓页写下你的发现吧。'][this.tab];
  }

  // updated 存储毫秒时间戳，在显示时按本地日期和时间格式化。
  private time(ms: number): string {
    const date = new Date(ms);
    // 月份由从零开始的索引转成人们习惯的自然月份，时分补成两位。
    return date.getFullYear() + '/' + (date.getMonth() + 1) + '/' + date.getDate() +
      '  ' + date.getHours().toString().padStart(2, '0') + ':' + date.getMinutes().toString().padStart(2, '0');
  }

  // 历史卡片显示题目、分数、交卷时间和提示次数，便于区分同题的多次作答。
  @Builder
  resultCard(attempt: Attempt) {
    Column({ space: 8 }) {
      // 预览图取正确作品，回看时再展示该局的选择和命中详情。
      Image((findClue(attempt.clueId) ?? CLUES[0]).answer.image)
        .width('100%').aspectRatio(2.15).objectFit(ImageFit.Cover).borderRadius(9)
      Row({ space: 8 }) {
        Text((findClue(attempt.clueId) ?? CLUES[0]).name).fontSize(19).fontWeight(FontWeight.Bold)
          .fontColor(INK).layoutWeight(1)
        Text(attempt.score + ' 分').fontColor(RUST).fontSize(19).fontWeight(FontWeight.Bold)
      }.width('100%')
      // 保留提示次数便于解释不同局次的分差。
      Text(this.time(attempt.updated) + '    ·    提示 ' + attempt.hints + ' 次    ·    回看 ›')
        .fontColor(MUTED).fontSize(14).width('100%')
    }.width('100%').padding(13).backgroundColor(Color.White).borderRadius(16)
    // 回看传入记录主键，详情页读取本局数据，不会重新创建草稿。
    .onClick(() => this.stack.pushPathByName('Reveal', attempt.id))
  }

  // 收藏和笔记共用作品卡片，图片与操作按钮都能进入同一幅作品的详情。
  @Builder
  workCard(entry: Entry, work: Artwork) {
    Column({ space: 9 }) {
      // 展墙保留作品完整画幅，避免把图像边缘的观察对象裁掉。
      Image(work.image).width('100%').aspectRatio(work.ratio).objectFit(ImageFit.Contain).borderRadius(9)
        .onClick(() => this.stack.pushPathByName('Work', entry.workId))
      Text(work.title).fontSize(19).fontWeight(FontWeight.Bold).fontColor(INK).width('100%')
      // 收藏页也可直接读到已保存的笔记，空笔记不占用展示高度。
      if (entry.note.length > 0) {
        Text(entry.note).fontSize(16).fontColor(MUTED).lineHeight(24).width('100%')
      }
      Row() {
        // 入口文案按当前标签说明主要操作，底层始终按作品编号导航。
        Button(this.tab === 1 ? '查看作品' : '编辑笔记')
          .fontColor(GREEN).backgroundColor(TINT).fontSize(15)
          .onClick(() => this.stack.pushPathByName('Work', entry.workId))
        Blank()
        // 取消收藏只属于收藏列表，笔记页不需要先收藏才能编辑。
        if (this.tab === 1) {
          Button('取消收藏').fontColor(RUST).backgroundColor(Color.White).fontSize(15)
            .onClick(() => this.remove(entry.workId))
        }
      }.width('100%')
    }.width('100%').padding(13).backgroundColor(Color.White).borderRadius(16)
  }

  // 顶部标签固定在滚动区之外，较长的作答历史也能直接切换到笔记。
  build() {
    NavDestination() {
      Column({ space: 12 }) {
        Header({ stack: this.stack, label: $r('app.string.wall') })
        Row({ space: 6 }) {
          // 等分宽度的标签按钮由同一份名称列表生成，选中状态只依赖 tab。
          ForEach(this.sections, (section: string, index: number) => {
            Button(section).layoutWeight(1).fontSize(15)
              .fontColor(this.tab === index ? Color.White : GREEN)
              .backgroundColor(this.tab === index ? GREEN : TINT)
              .onClick(() => {
                this.tab = index;
                // 之前的取消失败提示只属于原标签，切换时清除。
                this.message = '';
              })
          }, (section: string) => section)
        }.width('100%').padding({ left: 18, right: 18 })
        if (this.message) {
          Text(this.message).fontColor(RUST)
        }
        // 先处理加载和异常，最后才判断数据是否为空，防止闪现空列表提示。
        if (this.loading) {
          WaitView()
        } else if (this.failed) {
          Notice({ message: '无法加载展墙。', onAction: () => this.refresh() })
        // 历史和作品列表使用不同的空值判断，避免有成绩时误认为也有收藏。
        } else if (this.tab === 0 ? !this.history.length : !this.visibleEntries().length) {
          Notice({ message: this.emptyText(), action: '回到展厅', onAction: () => this.stack.pop() })
        } else {
          // 两类条目共用列表布局和列数，不在卡片内部处理屏幕适配。
          List({ space: 14 }) {
            if (this.tab === 0) {
              // 记录以局次为键，同一关卡重玩时不会合并两张成绩卡片。
              ForEach(this.history, (attempt: Attempt) => {
                ListItem() {
                  this.resultCard(attempt)
                }
              }, (attempt: Attempt) => 'record' + attempt.id)
            } else {
              // 作品以标签和馆藏号共同标识，避免跨标签复用错误的操作按钮。
              ForEach(this.visibleEntries(), (entry: Entry) => {
                ListItem() {
                  // 查询结果只保存作品编号，渲染时再从本地目录补齐图片和标题。
                  this.workCard(entry, (findByWork(entry.workId) ?? CLUES[0]).answer)
                }
              }, (entry: Entry) => this.tab + '-' + entry.workId)
            }
          }.lanes(this.lanes, 14).layoutWeight(1).width('100%').padding({ left: 18, right: 18, bottom: 18 })
        }
      }.width('100%').height('100%').backgroundColor(PAPER)
      // 宽度取实际页面区域，在横竖屏或分屏切换时更新列表列数。
      .onAreaChange((before: Area, after: Area) => {
        const width = Number(after.width);
        // 720 vp 起展示两列，1050 vp 起展示三列，窄屏保留单列阅读宽度。
        this.lanes = width >= 1050 ? 3 : (width >= 720 ? 2 : 1);
      })
    // 从详情退回时组件可能仍在栈中，使用 onShown 比只在首次创建时读库更合适。
    }.hideTitleBar(true).onShown(() => this.refresh())
  }
}
