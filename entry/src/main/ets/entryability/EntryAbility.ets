import { UIAbility } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';

// Stage 模型的主入口由 module.json5 中的 mainElement 指定。
// 窗口创建时只装载展厅，答题等子页面由 Index 内的导航栈管理。
export default class EntryAbility extends UIAbility {
  onWindowStageCreate(stage: window.WindowStage): void {
    // 资源路径要与 main_pages.json 中的根页面一致。
    stage.loadContent('pages/Index', (error) => {
      if (error.code) {
        // 此时页面可能还未创建，通过 HiLog 保留启动错误码。
        hilog.error(0x0000, 'ArtClues', '打开展厅失败 %{public}d', error.code);
      }
    });
  }
}
