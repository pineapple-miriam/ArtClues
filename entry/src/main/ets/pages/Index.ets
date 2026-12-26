import { common } from '@kit.AbilityKit';
import { DetailCrop } from '../components/Painting';
import { MuseumCaption } from '../components/MuseumCaption';
import { GOLD, GREEN, INK, MUTED, Notice, PAPER, RUST, TINT, WaitView } from '../components/Shared';
import { store } from '../data/ArtStore';
import { Clue, CLUES, Exhibition, EXHIBITIONS, findClue } from '../model/Catalog';
import { Attempt, IN_PROGRESS } from '../model/Game';
import { Collection } from './Collection';
import { Play } from './Play';
import { Reveal } from './Reveal';
import { Wall } from './Wall';

// Stage 入口装载的唯一根页面。除展厅内容外，还负责子页面的导航装配。
// 题库和游戏规则由 model 提供，页面不直接执行 SQL 或发送网络请求。
@Entry
@Component
struct Index {
  // 同一个 NavPathStack 传给子页面，返回、替换和清栈操作作用于同一条路径。
  private stack: NavPathStack = new NavPathStack();
  // busy 表示正在初始化，ready 表示数据库已可用。
  // 将两个状态分开，重试加载进度时仍能保留现有展厅。
  @State private busy: boolean = true;
  @State private ready: boolean = false;
  @State private error: string = '';
  // progress 只包含各题草稿和最近一次成绩，完整作答历史在个人展墙读取。
  @State private progress: Attempt[] = [];
  @State private finished: number = 0;
  // 封面先用包内作品显示，子组件取得有效图片后通过 @Link 更新路径。
  @State private coverUri: string = '';
  // 空字符串代表全部主题，筛选不会改动题库或清空答题进度。
  @State private theme: string = '';
  @State private twoColumns: boolean = false;

  // 在组件首次装载时打开本机存储，联网结果不参与答题入口的可用性判断。
  aboutToAppear(): void {
    this.open();
  }

  // 玩法采用弹窗展示，查看规则无需离开当前主题或改变导航栈。
  private rules(): void {
    this.getUIContext().showAlertDialog({
      // 标题和计分说明集中在字符串资源，避免在布局中维护长段文案。
      title: $r('app.string.rules_title'),
      message: $r('app.string.rules'),
      confirm: { value: '知道了', action: () => {} }
    });
  }

  // 建表完成后才能读取上次进度，避免子页面在存储未就绪时创建草稿。
  private async open(): Promise<void> {
    this.busy = true;
    try {
      // 从当前 UI 实例获取宿主上下文，供 ArkData 定位应用的数据库目录。
      await store.open(this.getUIContext().getHostContext() as common.UIAbilityContext);
      await this.refresh();
      this.ready = true;
    // 未能打开数据库时停在可重试状态，不允许用户进入无法保存的作答流程。
    } catch {
      this.error = '展厅暂时打不开，请检查本机存储空间后重试。';
    } finally {
      this.busy = false;
    }
  }

  // 进度读取失败与数据库未打开分开处理。前者可以单独重试，后者需重新初始化。
  private async refresh(): Promise<void> {
    try {
      this.progress = await store.progress();
      // 查询已按题目保留最后一局，只需排除草稿。0 分也表示用户已经完成过该题。
      this.finished = this.progress.filter((row: Attempt) => row.score !== IN_PROGRESS).length;
      // 完整更新列表和计数后才清除错误，防止重试过程中提前移除反馈。
      this.error = '';
    } catch {
      // 局部刷新出错时保持 ready，用户仍可浏览已有主题。
      this.error = '未能更新进度，点此重试。';
    }
  }

  // 一道题可以同时有历史成绩和重玩草稿，入口要区分继续与重新挑战。
  private status(clue: Clue): string {
    const active = this.progress.some((row: Attempt) => row.clueId === clue.id && row.score === IN_PROGRESS);
    const last = this.progress.find((row: Attempt) => row.clueId === clue.id && row.score !== IN_PROGRESS);
    // 有历史成绩时始终显示分数，再由是否存在活动草稿决定接下来的动作。
    if (last) {
      return '上次 ' + last.score + ' 分  ·  ' + (active ? '继续' : '再答一次');
    }
    return active ? '继续答题' : '开始观察';
  }

  // 筛选只影响下方主题列表，封面进度和快捷入口始终按全部题目计算。
  private themes(): Exhibition[] {
    return this.theme ? EXHIBITIONS.filter((exhibit: Exhibition) => exhibit.name === this.theme) : EXHIBITIONS;
  }

  // 每个题目只要有一条已提交记录就计入本展厅的完成数。
  private completed(exhibit: Exhibition): number {
    return exhibit.works.filter((clue: Clue) => this.progress.some((row: Attempt) =>
      row.clueId === clue.id && row.score !== IN_PROGRESS)).length;
  }

  // 快捷入口先找更新最晚的草稿，排序由 ArtStore.progress 保证。
  // 没有草稿时取题库中第一道未完成题，全部完成后回到第一题。
  private nextClue(): Clue {
    const draft = this.progress.find((row: Attempt) => row.score === IN_PROGRESS);
    const next = CLUES.find((clue: Clue) => !this.progress.some((row: Attempt) =>
      row.clueId === clue.id && row.score !== IN_PROGRESS));
    // 本地记录引用的旧题号可能已不在目录中，必要时退回首题。
    return (draft ? findClue(draft.clueId) : next) ?? CLUES[0];
  }

  // 文字与 nextClue 的选择策略对应，避免在已有草稿时误导用户新开一局。
  private nextLabel(): string {
    return this.progress.some((row: Attempt) => row.score === IN_PROGRESS) ?
      '继续上次答题' : (this.finished === CLUES.length ? '重温第一题' : '开始观察');
  }

  // 按路由名解释参数。只传稳定编号，详情页再读库或查目录恢复所需对象。
  // 这样历史回看和图鉴浏览可以复用同一个详情组件。
  @Builder
  destination(name: string, param: Object) {
    // Play 接收关卡字符串编号，查到题目后再交给答题页面。
    if (name === 'Play') {
      Play({ stack: this.stack, clue: findClue(param as string) ?? CLUES[0] })
    // Reveal 的参数是局次主键，能还原该局得分、提示次数和点击位置。
    } else if (name === 'Reveal') {
      Reveal({ stack: this.stack, recordId: param as number })
    // Work 从收藏或笔记进入，按作品编号展示解说，不关联某一次得分。
    } else if (name === 'Work') {
      Reveal({ stack: this.stack, workId: param as number })
    // 列表页自行加载数据，只需要导航栈来处理返回和进入详情。
    } else if (name === 'Wall') {
      Wall({ stack: this.stack })
    } else if (name === 'Collection') {
      Collection({ stack: this.stack })
    // 图鉴打开作品时隐藏线索区域和解说，避免在作答前直接给出答案。
    } else if (name === 'BrowseWork') {
      Reveal({ stack: this.stack, workId: param as number, previewOnly: true })
    }
  }

  // 首页封面固定选用海岸主题首幅作品，和下方资料组件使用同一馆藏来源。
  @Builder
  cover() {
    Stack({ alignContent: Alignment.BottomStart }) {
      // 下载图无法显示时清空路径，回退到包内图，进度文字保持可用。
      Image(this.coverUri || CLUES[3].answer.image).width('100%').height(205).objectFit(ImageFit.Cover)
        .onError(() => { this.coverUri = ''; })
      // 渐变只叠在封面，防止图片亮部影响标题和计分入口的可读性。
      Column().width('100%').height(205)
        .linearGradient({ angle: 180, colors: [['#000D231C', 0], ['#ED0D2D26', 1]] })
      Column({ space: 6 }) {
        Text('主题展厅    /    已完成 ' + this.finished + ' 题，共 ' + CLUES.length + ' 题')
          .fontColor(GOLD).fontSize(14).fontWeight(FontWeight.Medium)
        Text('从一处细节，认出一幅画').fontSize(22).fontWeight(FontWeight.Bold).fontColor(Color.White)
        Button($r('app.string.rules_title')).height(36).fontSize(14).backgroundColor(GOLD).fontColor(INK)
          .onClick(() => this.rules())
      }.alignItems(HorizontalAlign.Start).padding(18)
    }.width('100%').borderRadius(18).clip(true).backgroundColor(GREEN)
  }

  // 选中态只依赖当前主题名，全部主题按钮传空值即可复用同一逻辑。
  @Builder
  themeButton(label: string, value: string) {
    Button(label).height(38).fontSize(15)
      .backgroundColor(this.theme === value ? GREEN : TINT)
      .fontColor(this.theme === value ? Color.White : GREEN)
      .margin({ right: 8, bottom: 8 })
      .onClick(() => { this.theme = value; })
  }

  // 一个展厅共用标题、副标题和完成统计，下方按题库顺序生成关卡入口。
  @Builder
  collection(exhibit: Exhibition) {
    Column({ space: 8 }) {
      Row({ space: 10 }) {
        Text(exhibit.name).fontSize(22).fontWeight(FontWeight.Bold).fontColor(INK).layoutWeight(1)
        // 分子取当前主题的完成数，分母取本组实际题量，允许不同分组拥有不同题数。
        Text(this.completed(exhibit) + ' / ' + exhibit.works.length + ' 已完成')
          .fontSize(13).fontColor(GREEN)
      }.width('100%')
      Text(exhibit.subtitle).fontSize(14).fontColor(MUTED).margin({ bottom: 6 })
      // 关卡 id 作为渲染键，主题切换后仍可正确识别同一题。
      ForEach(exhibit.works, (clue: Clue) => {
        Row({ space: 14 }) {
          Column() {
            // 缩略图沿用未使用提示的取景规则，只改变视窗比例，避免预先露出整幅画。
            DetailCrop({ clue: clue, ratio: 1.25 })
          }.width(92)
          Column({ space: 7 }) {
            Text(clue.name).fontColor(INK).fontSize(18).fontWeight(FontWeight.Medium)
            // 进度变化后重新计算入口文案，无需修改静态题目对象。
            Text(this.status(clue)).fontColor(GREEN).fontSize(14)
          }.alignItems(HorizontalAlign.Start).layoutWeight(1)
          Text('›').fontSize(26).fontColor(GREEN).margin({ right: 6 })
        }
        .padding(10).width('100%').backgroundColor(Color.White).borderRadius(16)
        // 点击整行进入这道题，由 Play 决定新建还是恢复草稿。
        .onClick(() => this.stack.pushPathByName('Play', clue.id))
      }, (clue: Clue) => clue.id)
    }.alignItems(HorizontalAlign.Start).width('100%')
  }

  // 根布局固定顶部操作区，仅滚动下方展厅，长列表下仍能直接进入展墙。
  build() {
    Navigation(this.stack) {
      Column() {
        Row({ space: 10 }) {
          Image($r('app.media.app_icon')).width(40).height(40).borderRadius(12)
          Text($r('app.string.app_name')).fontColor(INK).fontSize(23).fontWeight(FontWeight.Bold).layoutWeight(1)
          // 展墙需要读取关系库，因此随数据库就绪状态一起开放。
          Button($r('app.string.wall')).fontSize(15).fontColor(GREEN).backgroundColor(TINT).height(40)
            .enabled(this.ready).onClick(() => this.stack.pushPathByName('Wall', 0))
        }.width('100%').padding({ top: 14, bottom: 12, left: 18, right: 18 })
        // 初次加载、初始化失败和正常展示互斥，避免短暂显示错误的零进度。
        if (this.busy) {
          WaitView()
        } else if (!this.ready) {
          Notice({ message: this.error, onAction: () => this.open() })
        } else {
          Scroll() {
            Column({ space: 16 }) {
              Column({ space: 8 }) {
                // 封面不等待在线请求，使用内置资源即可渲染整个顶部区域。
                this.cover()
                // compact 使用封面简版说明，和详情页共用实时来源标识及重试流程。
                MuseumCaption({ work: CLUES[3].answer, compact: true, uri: $coverUri })
              }
              // 作答和浏览分属两条路径，浏览作品不会创建草稿或改变分数。
              Row({ space: 10 }) {
                Button(this.nextLabel()).layoutWeight(1).height(44).fontSize(16).backgroundColor(GREEN)
                  .onClick(() => this.stack.pushPathByName('Play', this.nextClue().id))
                Button('浏览馆藏').layoutWeight(1).height(44).fontSize(16).fontColor(GREEN).backgroundColor(TINT)
                  // 图鉴无须关卡编号，传入的 0 只是路由占位值。
                  .onClick(() => this.stack.pushPathByName('Collection', 0))
              }.width('100%')
              // 重新读取进度失败时保留原列表，点击提示只刷新数据。
              if (this.error) {
                Text(this.error).fontColor(RUST).onClick(() => this.refresh())
              }
              // 主题按钮按可用宽度自动换行，防止窄屏最后一个主题被挤出屏幕。
              Flex({ wrap: FlexWrap.Wrap }) {
                this.themeButton('全部主题', '')
                ForEach(EXHIBITIONS, (exhibit: Exhibition) => {
                  this.themeButton(exhibit.name, exhibit.name)
                }, (exhibit: Exhibition) => exhibit.name)
              }.width('100%')
              // 栅格按十二份分配空间。全部主题在宽屏各占六份，筛选单组时占满一行。
              GridRow({ gutter: { x: 24, y: 24 } }) {
                ForEach(this.themes(), (exhibit: Exhibition) => {
                  GridCol({ span: this.twoColumns && !this.theme ? 6 : 12 }) {
                    this.collection(exhibit)
                  }
                }, (exhibit: Exhibition) => exhibit.name)
              }
              Text('克利夫兰艺术博物馆   ·   CC0 开放馆藏').fontSize(13).fontColor(MUTED)
            }
            .width('100%').constraintSize({ maxWidth: 1180 }).padding({ left: 18, right: 18, bottom: 30 })
            // 监听内容区的实际宽度，达到 660 vp 时允许并排展示两个主题。
            .onAreaChange((before: Area, after: Area) => {
              this.twoColumns = Number(after.width) >= 660;
            })
          }.width('100%').layoutWeight(1).align(Alignment.Top)
        }
      }.width('100%').height('100%').backgroundColor(PAPER)
    }
    // 使用栈式导航使返回目标明确，标题栏由各页面自行绘制。
    .mode(NavigationMode.Stack).hideTitleBar(true).navDestination(this.destination)
    // 从答题、揭晓或展墙返回时根页面可能没有重建。
    // 导航栏重新可见后读库，更新刚保存的成绩和草稿。
    .onNavBarStateChange((visible: boolean) => {
      if (visible && this.ready) {
        this.refresh();
      }
    })
  }
}
