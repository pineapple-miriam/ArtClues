import { GREEN, Header, INK, MUTED, PAPER, TINT } from '../components/Shared';
import { Artwork, Clue, CLUES } from '../model/Catalog';

// 图鉴提供不依赖答题记录的浏览入口，可直接查看全部内置作品。
// 从详情退栈时保留当前搜索词，便于连续比较同一组结果。
@Component
export struct Collection {
  stack: NavPathStack = new NavPathStack();
  // 搜索词和列数只影响本页显示，不写入用户的答题进度。
  @State private query: string = '';
  @State private columns: number = 2;
  // 每题有唯一的答案作品，直接从题库取得图鉴列表，避免重复维护目录。
  private readonly works: Artwork[] = CLUES.map((clue: Clue) => clue.answer);

  // 在本机匹配中文题名、画家和英文原题，断网时同样可检索。
  // 英文比较忽略大小写，空关键字会命中所有作品。
  private matches(): Artwork[] {
    const keyword = this.query.trim().toLowerCase();
    return this.works.filter((work: Artwork) =>
      work.title.includes(keyword) || work.artist.includes(keyword) ||
      work.original.toLowerCase().includes(keyword));
  }

  // 图鉴侧重看全画，缩略图使用 Contain 保留不同长宽比作品的边缘。
  @Builder
  card(work: Artwork) {
    Column({ space: 7 }) {
      Image(work.image).width('100%').height(128).objectFit(ImageFit.Contain)
        .borderRadius(8).backgroundColor(PAPER)
      // 卡片只展示一行题名和作者信息，避免长标题挤乱同一行的缩略图。
      Text(work.title).fontSize(16).fontWeight(FontWeight.Medium).fontColor(INK)
        .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).width('100%')
      Text(work.artist + ' · ' + work.date).fontSize(13).fontColor(MUTED)
        .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).width('100%')
    }
    .width('100%').padding(10).backgroundColor(Color.White).borderRadius(14)
    // BrowseWork 传作品编号。首页解析路由时开启 previewOnly，隐藏金圈和计分。
    .onClick(() => this.stack.pushPathByName('BrowseWork', work.id))
  }

  build() {
    NavDestination() {
      Column() {
        // 标题栏和搜索框放在列表外，滚动图鉴时仍可直接修改筛选条件。
        Header({ stack: this.stack, label: '馆藏图鉴' })
        Column({ space: 10 }) {
          // 输入变化由 @State 驱动，结果数和作品列表共享同一过滤函数。
          TextInput({ text: this.query, placeholder: '搜索作品名或画家' })
            .width('100%').height(44).fontColor(INK).backgroundColor(Color.White)
            .onChange((value: string) => { this.query = value; })
          Text(this.matches().length + ' 幅作品 · 克利夫兰艺术博物馆')
            .fontColor(GREEN).fontSize(14).width('100%')
          // 无匹配时保留原查询，并提供一键恢复全目录的入口。
          if (this.matches().length === 0) {
            Text('未找到相关作品').fontColor(MUTED).fontSize(16).padding(16)
            Button('清除搜索').backgroundColor(TINT).fontColor(GREEN)
              .onClick(() => { this.query = ''; })
          } else {
            // 只有作品区参与滚动，列表按当前容器宽度重新分列。
            List({ space: 12 }) {
              // 用馆藏编号作为稳定键，过滤后同一位置可能已经换成另一幅画。
              ForEach(this.matches(), (work: Artwork) => {
                ListItem() {
                  this.card(work)
                }
              }, (work: Artwork) => work.id.toString())
            }.lanes(this.columns, 12).width('100%').layoutWeight(1)
          }
        }
        // 宽屏限制内容最大宽度，保持图鉴和展厅主体对齐。
        .width('100%').constraintSize({ maxWidth: 1180 }).layoutWeight(1)
        .padding({ left: 18, right: 18, bottom: 16 })
        // 按可用宽度切换 2、3、4 列，分屏时也能适配，无需识别设备型号。
        .onAreaChange((before: Area, after: Area) => {
          const width = Number(after.width);
          // 两个分界值按 vp 判断，保证窄容器里的作品标题有足够空间。
          this.columns = width >= 1000 ? 4 : (width >= 630 ? 3 : 2);
        })
      }.width('100%').height('100%').backgroundColor(PAPER)
    }.hideTitleBar(true)
  }
}
