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

@Entry
@Component
struct Index {
  private stack: NavPathStack = new NavPathStack();
  @State private busy: boolean = true;
  @State private ready: boolean = false;
  @State private error: string = '';
  @State private progress: Attempt[] = [];
  @State private finished: number = 0;
  @State private coverUri: string = '';
  @State private theme: string = '';
  @State private twoColumns: boolean = false;

  aboutToAppear(): void {
    this.open();
  }

  private rules(): void {
    this.getUIContext().showAlertDialog({
      title: $r('app.string.rules_title'),
      message: $r('app.string.rules'),
      confirm: { value: '知道了', action: () => {} }
    });
  }

  private async open(): Promise<void> {
    this.busy = true;
    try {
      await store.open(this.getUIContext().getHostContext() as common.UIAbilityContext);
      await this.refresh();
      this.ready = true;
    } catch {
      this.error = '展厅暂时打不开，请检查本机存储空间后重试。';
    } finally {
      this.busy = false;
    }
  }

  private async refresh(): Promise<void> {
    try {
      this.progress = await store.progress();
      this.finished = this.progress.filter((row: Attempt) => row.score !== IN_PROGRESS).length;
      this.error = '';
    } catch {
      this.error = '未能更新进度，点此重试。';
    }
  }

  private status(clue: Clue): string {
    const active = this.progress.some((row: Attempt) => row.clueId === clue.id && row.score === IN_PROGRESS);
    const last = this.progress.find((row: Attempt) => row.clueId === clue.id && row.score !== IN_PROGRESS);
    if (last) {
      return '上次 ' + last.score + ' 分  ·  ' + (active ? '继续' : '再答一次');
    }
    return active ? '继续答题' : '开始观察';
  }

  private themes(): Exhibition[] {
    return this.theme ? EXHIBITIONS.filter((exhibit: Exhibition) => exhibit.name === this.theme) : EXHIBITIONS;
  }

  private completed(exhibit: Exhibition): number {
    return exhibit.works.filter((clue: Clue) => this.progress.some((row: Attempt) =>
      row.clueId === clue.id && row.score !== IN_PROGRESS)).length;
  }

  private nextClue(): Clue {
    const draft = this.progress.find((row: Attempt) => row.score === IN_PROGRESS);
    const next = CLUES.find((clue: Clue) => !this.progress.some((row: Attempt) =>
      row.clueId === clue.id && row.score !== IN_PROGRESS));
    return (draft ? findClue(draft.clueId) : next) ?? CLUES[0];
  }

  private nextLabel(): string {
    return this.progress.some((row: Attempt) => row.score === IN_PROGRESS) ?
      '继续上次答题' : (this.finished === CLUES.length ? '重温第一题' : '开始观察');
  }

  @Builder
  destination(name: string, param: Object) {
    if (name === 'Play') {
      Play({ stack: this.stack, clue: findClue(param as string) ?? CLUES[0] })
    } else if (name === 'Reveal') {
      Reveal({ stack: this.stack, recordId: param as number })
    } else if (name === 'Work') {
      Reveal({ stack: this.stack, workId: param as number })
    } else if (name === 'Wall') {
      Wall({ stack: this.stack })
    } else if (name === 'Collection') {
      Collection({ stack: this.stack })
    } else if (name === 'BrowseWork') {
      Reveal({ stack: this.stack, workId: param as number, previewOnly: true })
    }
  }

  @Builder
  cover() {
    Stack({ alignContent: Alignment.BottomStart }) {
      Image(this.coverUri || CLUES[3].answer.image).width('100%').height(205).objectFit(ImageFit.Cover)
        .onError(() => { this.coverUri = ''; })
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

  @Builder
  themeButton(label: string, value: string) {
    Button(label).height(38).fontSize(15)
      .backgroundColor(this.theme === value ? GREEN : TINT)
      .fontColor(this.theme === value ? Color.White : GREEN)
      .margin({ right: 8, bottom: 8 })
      .onClick(() => { this.theme = value; })
  }

  @Builder
  collection(exhibit: Exhibition) {
    Column({ space: 8 }) {
      Row({ space: 10 }) {
        Text(exhibit.name).fontSize(22).fontWeight(FontWeight.Bold).fontColor(INK).layoutWeight(1)
        Text(this.completed(exhibit) + ' / ' + exhibit.works.length + ' 已完成')
          .fontSize(13).fontColor(GREEN)
      }.width('100%')
      Text(exhibit.subtitle).fontSize(14).fontColor(MUTED).margin({ bottom: 6 })
      ForEach(exhibit.works, (clue: Clue) => {
        Row({ space: 14 }) {
          Column() {
            DetailCrop({ clue: clue, ratio: 1.25 })
          }.width(92)
          Column({ space: 7 }) {
            Text(clue.name).fontColor(INK).fontSize(18).fontWeight(FontWeight.Medium)
            Text(this.status(clue)).fontColor(GREEN).fontSize(14)
          }.alignItems(HorizontalAlign.Start).layoutWeight(1)
          Text('›').fontSize(26).fontColor(GREEN).margin({ right: 6 })
        }
        .padding(10).width('100%').backgroundColor(Color.White).borderRadius(16)
        .onClick(() => this.stack.pushPathByName('Play', clue.id))
      }, (clue: Clue) => clue.id)
    }.alignItems(HorizontalAlign.Start).width('100%')
  }

  build() {
    Navigation(this.stack) {
      Column() {
        Row({ space: 10 }) {
          Image($r('app.media.app_icon')).width(40).height(40).borderRadius(12)
          Text($r('app.string.app_name')).fontColor(INK).fontSize(23).fontWeight(FontWeight.Bold).layoutWeight(1)
          Button($r('app.string.wall')).fontSize(15).fontColor(GREEN).backgroundColor(TINT).height(40)
            .enabled(this.ready).onClick(() => this.stack.pushPathByName('Wall', 0))
        }.width('100%').padding({ top: 14, bottom: 12, left: 18, right: 18 })
        if (this.busy) {
          WaitView()
        } else if (!this.ready) {
          Notice({ message: this.error, onAction: () => this.open() })
        } else {
          Scroll() {
            Column({ space: 16 }) {
              Column({ space: 8 }) {
                this.cover()
                MuseumCaption({ work: CLUES[3].answer, compact: true, uri: $coverUri })
              }
              Row({ space: 10 }) {
                Button(this.nextLabel()).layoutWeight(1).height(44).fontSize(16).backgroundColor(GREEN)
                  .onClick(() => this.stack.pushPathByName('Play', this.nextClue().id))
                Button('浏览馆藏').layoutWeight(1).height(44).fontSize(16).fontColor(GREEN).backgroundColor(TINT)
                  .onClick(() => this.stack.pushPathByName('Collection', 0))
              }.width('100%')
              if (this.error) {
                Text(this.error).fontColor(RUST).onClick(() => this.refresh())
              }
              Flex({ wrap: FlexWrap.Wrap }) {
                this.themeButton('全部主题', '')
                ForEach(EXHIBITIONS, (exhibit: Exhibition) => {
                  this.themeButton(exhibit.name, exhibit.name)
                }, (exhibit: Exhibition) => exhibit.name)
              }.width('100%')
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
            .onAreaChange((before: Area, after: Area) => {
              this.twoColumns = Number(after.width) >= 660;
            })
          }.width('100%').layoutWeight(1).align(Alignment.Top)
        }
      }.width('100%').height('100%').backgroundColor(PAPER)
    }
    .mode(NavigationMode.Stack).hideTitleBar(true).navDestination(this.destination)
    .onNavBarStateChange((visible: boolean) => {
      if (visible && this.ready) {
        this.refresh();
      }
    })
  }
}
