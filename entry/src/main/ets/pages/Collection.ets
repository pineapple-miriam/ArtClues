import { GREEN, Header, INK, MUTED, PAPER, TINT } from '../components/Shared';
import { Artwork, Clue, CLUES } from '../model/Catalog';

@Component
export struct Collection {
  stack: NavPathStack = new NavPathStack();
  @State private query: string = '';
  @State private columns: number = 2;
  private readonly works: Artwork[] = CLUES.map((clue: Clue) => clue.answer);

  private matches(): Artwork[] {
    const keyword = this.query.trim().toLowerCase();
    return this.works.filter((work: Artwork) =>
      work.title.includes(keyword) || work.artist.includes(keyword) ||
      work.original.toLowerCase().includes(keyword));
  }

  @Builder
  card(work: Artwork) {
    Column({ space: 7 }) {
      Image(work.image).width('100%').height(128).objectFit(ImageFit.Contain)
        .borderRadius(8).backgroundColor(PAPER)
      Text(work.title).fontSize(16).fontWeight(FontWeight.Medium).fontColor(INK)
        .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).width('100%')
      Text(work.artist + ' · ' + work.date).fontSize(13).fontColor(MUTED)
        .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).width('100%')
    }
    .width('100%').padding(10).backgroundColor(Color.White).borderRadius(14)
    .onClick(() => this.stack.pushPathByName('BrowseWork', work.id))
  }

  build() {
    NavDestination() {
      Column() {
        Header({ stack: this.stack, label: '馆藏图鉴' })
        Column({ space: 10 }) {
          TextInput({ text: this.query, placeholder: '搜索作品名或画家' })
            .width('100%').height(44).fontColor(INK).backgroundColor(Color.White)
            .onChange((value: string) => { this.query = value; })
          Text(this.matches().length + ' 幅作品 · 克利夫兰艺术博物馆')
            .fontColor(GREEN).fontSize(14).width('100%')
          if (this.matches().length === 0) {
            Text('未找到相关作品').fontColor(MUTED).fontSize(16).padding(16)
            Button('清除搜索').backgroundColor(TINT).fontColor(GREEN)
              .onClick(() => { this.query = ''; })
          } else {
            List({ space: 12 }) {
              ForEach(this.matches(), (work: Artwork) => {
                ListItem() {
                  this.card(work)
                }
              }, (work: Artwork) => work.id.toString())
            }.lanes(this.columns, 12).width('100%').layoutWeight(1)
          }
        }
        .width('100%').constraintSize({ maxWidth: 1180 }).layoutWeight(1)
        .padding({ left: 18, right: 18, bottom: 16 })
        .onAreaChange((before: Area, after: Area) => {
          const width = Number(after.width);
          this.columns = width >= 1000 ? 4 : (width >= 630 ? 3 : 2);
        })
      }.width('100%').height('100%').backgroundColor(PAPER)
    }.hideTitleBar(true)
  }
}
