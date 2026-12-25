import { Artwork, Clue } from './Catalog';

// 一次作答从草稿到成绩沿用同一行记录，id 由数据库分配。
// choice 记录馆藏编号，候选图换序后仍能识别选中的画。
// x、y 以完整画幅左上角为原点，分别占图宽和图高的比例。
export interface Attempt {
  id: number;
  clueId: string;
  choice: number;
  x: number;
  y: number;
  hints: number;
  score: number;
  updated: number;
}

// 0 分是有效成绩，单独用负值表示尚未交卷。
export const IN_PROGRESS: number = -1;
export const NOTE_LIMIT: number = 120;

// 读库前用 id=0 占位。坐标 0 可能落在边界上，未落点用 -1 表示。
export function blankAttempt(clueId: string): Attempt {
  return { id: 0, clueId: clueId, choice: 0, x: -1, y: -1, hints: 0, score: IN_PROGRESS, updated: 0 };
}

// 换图后旧位置已失去含义。同一幅图重复点选则保留原标记。
// 提示消耗属于整局，换图不能重置。
export function choose(attempt: Attempt, work: Artwork): void {
  if (attempt.choice !== work.id) {
    attempt.choice = work.id;
    attempt.x = -1;
    attempt.y = -1;
  }
}

// 页面和存储层共用这组条件，按钮禁用与实际写库的判断保持一致。
// 草稿可以只完成选画，正式提交必须同时有合法落点。
export function canSubmit(clue: Clue, attempt: Attempt): boolean {
  return attempt.clueId === clue.id && attempt.score === IN_PROGRESS &&
    clue.choices.some((work: Artwork) => work.id === attempt.choice) &&
    attempt.x >= 0 && attempt.x <= 1 && attempt.y >= 0 && attempt.y <= 1 &&
    Number.isInteger(attempt.hints) && attempt.hints >= 0 && attempt.hints <= 2;
}

// 用两个半轴分别缩放偏移量，将椭圆换算成单位圆。
// 例如同时偏离一个横半径和一个纵半径的点在矩形内，却在椭圆外。
export function inTarget(clue: Clue, x: number, y: number): boolean {
  const dx = (x - clue.centerX) / clue.radiusX;
  const dy = (y - clue.centerY) / clue.radiusY;
  // 边界也算命中，容纳归一化计算带来的浮点舍入误差。
  return dx * dx + dy * dy <= 1 + 1e-9;
}

// 保留分项供揭晓页解释得分，数据库只保存本局总分及原始操作。
export interface Points {
  picture: number;
  position: number;
  penalty: number;
  total: number;
}

// 调用方先校验作答状态。选错图时，即使比例坐标相同也不能得定位分。
export function pointsFor(clue: Clue, attempt: Attempt): Points {
  const picture = attempt.choice === clue.answer.id ? 60 : 0;
  const position = picture > 0 && inTarget(clue, attempt.x, attempt.y) ? 40 : 0;
  // 每次扩大观察范围扣 10 分，扣分后总分最低为 0。
  const penalty = attempt.hints * 10;
  return { picture: picture, position: position, penalty: penalty, total: Math.max(0, picture + position - penalty) };
}

// 四个值都是原图的相对量，可直接用于不同尺寸的缩略图和答题图。
export interface Crop {
  left: number;
  top: number;
  width: number;
  height: number;
}

// 视窗保持固定比例。靠近边缘时将取景框往画内移，避免泄露空白边。
export function cropFor(clue: Clue, hints: number, ratio: number): Crop {
  // 初始和两档提示依次展示原图高度的 14%、29%、52%。
  // 视窗比原画更宽时还要限制高度，防止换算出的取景宽度超过整幅图。
  const heights: number[] = [0.14, 0.29, 0.52];
  const height = Math.min(heights[hints], clue.answer.ratio / ratio);
  // ratio 是视窗宽高比，原画宽高比用来把高度占比换成宽度占比。
  const width = height * ratio / clue.answer.ratio;
  return {
    // 左上角的上限需减去取景框本身的尺寸，右边和下边才能留在画内。
    left: Math.max(0, Math.min(clue.centerX - width / 2, 1 - width)),
    top: Math.max(0, Math.min(clue.centerY - height / 2, 1 - height)),
    width: width, height: height
  };
}

// 笔记输入提示和入库校验按 Unicode 码点计数，避免把代理对算作两个字。
export function countCharacters(value: string): number {
  return Array.from(value).length;
}
