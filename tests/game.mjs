// 只加载不依赖设备的关卡和判分逻辑，资源名代替 ArkUI 的图片句柄。
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';

function readModel(name) {
  return readFileSync(new URL('../entry/src/main/ets/model/' + name + '.ets', import.meta.url), 'utf8');
}
// 拼接实际题库和判分函数，去掉设备侧导入后直接执行，避免测试复制一份算法。
const sources = readModel('Catalog') + '\n' + readModel('Game').replace(/^import .*$/m, '');
const js = 'const $r = key => key;\n' + stripTypeScriptTypes(sources);
const game = await import('data:text/javascript;base64,' + Buffer.from(js).toString('base64'));
const { CLUES, canSubmit, choose, pointsFor, cropFor, inTarget } = game;
// 检查题目和作品两个维度的唯一性，确保从记录或图鉴都能定位到唯一答案。
assert.equal(CLUES.length, 12);
assert.equal(new Set(CLUES.map(c => c.id)).size, CLUES.length);
assert.equal(new Set(CLUES.map(c => c.answer.id)).size, CLUES.length);
for (const clue of CLUES) {
  // 三个选项不得重复，选画前及未落点时都不应允许交卷。
  assert.equal(new Set(clue.choices.map(work => work.id)).size, 3);
  const a = game.blankAttempt(clue.id);
  assert.equal(canSubmit(clue, a), false);
  choose(a, clue.answer);
  assert.equal(canSubmit(clue, a), false);
  // 对比椭圆边界与外接矩形角点，区分精确命中和简单矩形判断。
  assert(inTarget(clue, clue.centerX + clue.radiusX, clue.centerY));
  assert(!inTarget(clue, clue.centerX + clue.radiusX, clue.centerY + clue.radiusY));
  // 遍历无提示、一次提示和两次提示，检验每档扣分。
  for (let hints = 0; hints <= 2; hints++) {
    a.hints = hints;
    // 同一个目标在三种显示宽度下换算成局部坐标，再归一化送入判分逻辑。
    // 这里校验坐标与分数，实际触摸及旋转仍需在设备上验证。
    for (const width of [280, 360, 720]) {
      const height = width / clue.answer.ratio;
      a.x = (width * clue.centerX) / width;
      a.y = (height * clue.centerY) / height;
      assert(canSubmit(clue, a));
      assert.equal(pointsFor(clue, a).total, 100 - hints * 10);
    }
    // 取左上角作为未命中样例，选对原图仍应保留选画分。
    a.x = 0;
    a.y = 0;
    assert.equal(pointsFor(clue, a).total, 60 - hints * 10);
    // 覆盖正方形、答题视窗和整幅原画三种比例。
    // 要求视野在画内、包含目标中心，且每使用一次提示都能看到更多内容。
    for (const ratio of [1, 1.75, clue.answer.ratio]) {
      const rect = cropFor(clue, hints, ratio);
      assert(rect.left >= 0 && rect.top >= 0 && rect.left + rect.width <= 1 && rect.top + rect.height <= 1);
      assert(clue.centerX >= rect.left && clue.centerX <= rect.left + rect.width);
      assert(clue.centerY >= rect.top && clue.centerY <= rect.top + rect.height);
      if (hints) assert(rect.height > cropFor(clue, hints - 1, ratio).height);
    }
  }
  // 换成干扰图后先检查旧坐标是否清空，再故意点在正确的比例坐标上。
  // 即使坐标命中，选错原图也不得获得定位分。
  choose(a, clue.choices.find(work => work.id !== clue.answer.id));
  assert.equal(a.x, -1);
  assert.equal(a.y, -1);
  a.x = clue.centerX;
  a.y = clue.centerY;
  assert.equal(pointsFor(clue, a).total, 0);
  // 分别模拟超额提示和已交卷的零分记录，二者均不得再提交。
  a.hints = 3;
  assert.equal(canSubmit(clue, a), false);
  a.hints = 2;
  a.score = 0;
  assert.equal(canSubmit(clue, a), false);
}
// 补充平面字符在 UTF-16 中占两个码元，笔记应按一个码点计。
assert.equal(game.countCharacters('画🖼'), 2);
console.log('通过 12 题的选图、定位、提示、裁剪、提交状态及字符计数检查');
