import { DetailCrop, Painting } from '../components/Painting';
import { GREEN, Header, INK, MUTED, Notice, PAPER, RUST, TINT, WaitView } from '../components/Shared';
import { store } from '../data/ArtStore';
import { Artwork, Clue, CLUES } from '../model/Catalog';
import { Attempt, blankAttempt, canSubmit, choose } from '../model/Game';

// 答题页只持有当前关卡和本局草稿。判分与入库分别委托给 Game 和 ArtStore。
// 选图、提示和点位变化可直接更新画面，正式交卷则等待写库成功。
@Component
export struct Play {
  // 来自首页的导航栈和关卡在本次页面生命周期内保持不变。
  stack: NavPathStack = new NavPathStack();
  clue: Clue = CLUES[0];
  // 草稿中的 choice、x、y 和 hints 同时驱动提示图、候选高亮与原画标记。
  @State private draft: Attempt = blankAttempt('');
  @State private loading: boolean = true;
  // 提交期间锁定编辑与返回，避免本局结束后继续触发旧的草稿写入。
  @State private submitting: boolean = false;
  @State private warning: string = '';
  // 操作序号只用于判断回调是否过期，实际的写入顺序由存储层保证。
  private change: number = 0;

  // 进入题目先请求本局记录，防止展示上一题的临时状态。
  aboutToAppear(): void {
    this.load();
  }

  // resume 用题目编号找到未交卷的一行，已有提示次数与落点会一起恢复。
  private async load(): Promise<void> {
    this.loading = true;
    try {
      this.draft = await store.resume(this.clue);
      this.warning = '';
    // 读取失败时占位记录仍为 id=0，页面只允许重试，不保存虚假的新局次。
    } catch {
      this.warning = '没有读到答题进度，请重新打开这道题。';
    } finally {
      this.loading = false;
    }
  }

  // 自动保存不阻塞下一次点选。每次操作取得自己的序号。
  // 先前写入的成功或失败可能在下一次操作后返回，只允许最新操作更新提示。
  private async persist(): Promise<void> {
    const current = ++this.change;
    try {
      await store.save(this.draft);
      // 只有本次改动仍是最新一次，才可以移除未保存提醒。
      if (current === this.change) {
        this.warning = '';
      }
    } catch {
      // 重试时读取界面上的最新草稿，不恢复到报错时的旧落点。
      if (current === this.change) {
        this.warning = '这次改动尚未保存，点此重试。';
      }
    }
  }

  // 正式提交需同时满足题号、候选、坐标、提示次数与草稿状态约束。
  // 按钮禁用之外再检查一次，拦截短时间内到达的第二次点击。
  private async submit(): Promise<void> {
    if (this.submitting || !canSubmit(this.clue, this.draft)) {
      return;
    }
    this.submitting = true;
    try {
      // 显式传入题目触发结算。数据库先处理前面排队的自动保存，再写入分数。
      await store.save(this.draft, this.clue);
      // 异步操作完成时核对栈顶，避免覆盖已经打开的其他类型页面。
      if (this.stack.getAllPathName().pop() === 'Play') {
        // 用揭晓页替换答题页，返回时不会再次进入已结算的表单。
        // 传递本次记录的主键，即使同题重玩也能找到对应的一局。
        this.stack.replacePathByName('Reveal', this.draft.id);
      }
    } catch {
      // 失败后解除交卷锁，保留画面和用户已有的定位。
      this.warning = '提交失败，落点已保留，请再次提交。';
      this.submitting = false;
    }
  }

  // 候选查找按馆藏编号进行，选项字母仅表示显示顺序。
  private selected(): Artwork {
    return this.clue.choices.find((work: Artwork) => work.id === this.draft.choice) ?? this.clue.choices[0];
  }

  // 线索区使用固定的提问和动态取景图，提示改变可见范围，不改变目标椭圆。
  @Builder
  clues() {
    Column({ space: 12 }) {
      Text(this.clue.question).fontColor(INK).fontSize(23).fontWeight(FontWeight.Bold).width('100%')
      // DetailCrop 根据使用次数放宽视野，扣分由提交时的统一规则计算。
      DetailCrop({ clue: this.clue, hints: this.draft.hints })
      Row({ space: 8 }) {
        Text('提示 ' + this.draft.hints + ' / 2').fontColor(MUTED).fontSize(14)
        Blank()
        // 把单次代价显示在操作入口，便于用户决定是否扩大范围。
        Button(this.draft.hints < 2 ? '扩大范围  −10 分' : '已展开全部提示')
          .height(38).fontSize(14).fontColor(GREEN).backgroundColor(TINT)
          .enabled(this.draft.hints < 2)
          .onClick(() => {
            // 事件内也检查上限，防止快速点击使视窗档位越界。
            if (this.draft.hints < 2) {
              this.draft.hints++;
              // 提示消耗立即存入草稿，退出再进入时保留原档位。
              this.persist();
            }
          })
      }.width('100%')
      // 三个候选保持相同的预览框，完整显示不同画幅供用户比较。
      Text('01   选择原画   +60').fontColor(GREEN).fontWeight(FontWeight.Medium).width('100%')
      Row({ space: 8 }) {
        // 选中态同时使用底色与对勾，用户可以直接确认提交前的选择。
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
            // 只有更换作品才清除位置，重复点选当前作品保留标记。
            choose(this.draft, work);
            this.persist();
          })
        }, (work: Artwork) => work.id.toString())
      }.width('100%')
    }.width('100%')
  }

  // 定位区始终显示整幅候选画，局部提示图的裁剪坐标不能直接用于标记。
  @Builder
  location() {
    Column({ space: 12 }) {
      Text('02   在画里点出线索   +40').fontColor(GREEN).fontWeight(FontWeight.Medium).width('100%')
      // 未选图时显示操作说明，避免默认候选被误认为已选。
      if (this.draft.choice > 0) {
        Painting({
          work: this.selected(), x: this.draft.x, y: this.draft.y,
          // 画框回传相对位置。两个坐标都更新后再存一次，避免写入半个点。
          onMark: (x: number, y: number) => {
            this.draft.x = x;
            this.draft.y = y;
            this.persist();
          }
        })
        // 坐标为负值表示还未定位。重选原画时恢复首次落点提示。
        Text(this.draft.x < 0 ? '轻点画面放置标记' : '再点一次可以移动标记，换画会清除标记')
          .fontColor(MUTED).fontSize(14).width('100%')
      } else {
        Text('先从三幅作品中选一幅').fontSize(16).fontColor(MUTED)
          .width('100%').aspectRatio(1.6).textAlign(TextAlign.Center).backgroundColor(TINT).borderRadius(12)
      }
      // 保存失败不会清除正在编辑的答案，点击文案可以重试写入。
      if (this.warning) {
        Text(this.warning).fontSize(14).fontColor(RUST).onClick(() => this.persist())
      }
      // 需要在当前候选画上完成一次合法定位才允许交卷。
      Button(this.submitting ? '正在揭晓…' : '提交答案')
        .height(48).width('100%').fontSize(17).backgroundColor(GREEN)
        .enabled(canSubmit(this.clue, this.draft) && !this.submitting)
        .onClick(() => this.submit())
    }.width('100%')
  }

  // 页面按加载状态显示等待、重试或实际答题内容。
  build() {
    NavDestination() {
      Column() {
        // 标题栏和下方系统返回回调都使用同一个提交锁。
        Header({ stack: this.stack, label: this.clue.name, locked: this.submitting })
        if (this.loading) {
          WaitView()
        // 未取得数据库主键时只重试初始化，不允许用户继续编辑占位记录。
        } else if (this.draft.id === 0) {
          Notice({ message: this.warning, onAction: () => this.load() })
        } else {
          Scroll() {
            // 根据容器宽度设置 720 vp 断点。窄布局上下排列，宽布局为两区分配等宽栅格。
            GridRow({ gutter: { x: 24, y: 20 }, breakpoints: {
              value: ['720vp'], reference: BreakpointsReference.ComponentSize
            } }) {
              // 线索区与操作区共用同一份 draft，布局调整时无需互相传递临时状态。
              GridCol({ span: { xs: 12, sm: 6 } }) {
                this.clues()
              }
              GridCol({ span: { xs: 12, sm: 6 } }) {
                this.location()
              }
            }
            // 限制内容最大宽度，画幅过高时仍可纵向滚动到提交按钮。
            .width('100%').constraintSize({ maxWidth: 1180 }).padding({ left: 18, right: 18, top: 8, bottom: 32 })
            // 在交卷结果返回前冻结输入，保持画面和正在写入的记录一致。
            .enabled(!this.submitting)
          }.layoutWeight(1).width('100%').align(Alignment.Top)
        }
      }.width('100%').height('100%').backgroundColor(PAPER)
    // 交卷期间消费系统返回事件，普通返回则让导航栈按默认方式退栈。
    }.hideTitleBar(true).onBackPressed(() => this.submitting)
  }
}
