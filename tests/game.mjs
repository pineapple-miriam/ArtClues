// 只加载不依赖设备的关卡和判分逻辑，资源名代替 ArkUI 的图片句柄。
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';

function readModel(name) {
  return readFileSync(new URL('../entry/src/main/ets/model/' + name + '.ets', import.meta.url), 'utf8');
}
const sources = readModel('Catalog') + '\n' + readModel('Game').replace(/^import .*$/m, '');
const js = 'const $r = key => key;\n' + stripTypeScriptTypes(sources);
const game = await import('data:text/javascript;base64,' + Buffer.from(js).toString('base64'));
const { CLUES, canSubmit, choose, pointsFor, cropFor, inTarget } = game;
assert.equal(CLUES.length, 12);
assert.equal(new Set(CLUES.map(c => c.id)).size, CLUES.length);
assert.equal(new Set(CLUES.map(c => c.answer.id)).size, CLUES.length);
for (const clue of CLUES) {
  assert.equal(new Set(clue.choices.map(work => work.id)).size, 3);
  const a = game.blankAttempt(clue.id);
  assert.equal(canSubmit(clue, a), false);
  choose(a, clue.answer);
  assert.equal(canSubmit(clue, a), false);
  assert(inTarget(clue, clue.centerX + clue.radiusX, clue.centerY));
  assert(!inTarget(clue, clue.centerX + clue.radiusX, clue.centerY + clue.radiusY));
  for (let hints = 0; hints <= 2; hints++) {
    a.hints = hints;
    for (const width of [280, 360, 720]) {
      const height = width / clue.answer.ratio;
      a.x = (width * clue.centerX) / width;
      a.y = (height * clue.centerY) / height;
      assert(canSubmit(clue, a));
      assert.equal(pointsFor(clue, a).total, 100 - hints * 10);
    }
    a.x = 0;
    a.y = 0;
    assert.equal(pointsFor(clue, a).total, 60 - hints * 10);
    for (const ratio of [1, 1.75, clue.answer.ratio]) {
      const rect = cropFor(clue, hints, ratio);
      assert(rect.left >= 0 && rect.top >= 0 && rect.left + rect.width <= 1 && rect.top + rect.height <= 1);
      assert(clue.centerX >= rect.left && clue.centerX <= rect.left + rect.width);
      assert(clue.centerY >= rect.top && clue.centerY <= rect.top + rect.height);
      if (hints) assert(rect.height > cropFor(clue, hints - 1, ratio).height);
    }
  }
  choose(a, clue.choices.find(work => work.id !== clue.answer.id));
  assert.equal(a.x, -1);
  assert.equal(a.y, -1);
  a.x = clue.centerX;
  a.y = clue.centerY;
  assert.equal(pointsFor(clue, a).total, 0);
  a.hints = 3;
  assert.equal(canSubmit(clue, a), false);
  a.hints = 2;
  a.score = 0;
  assert.equal(canSubmit(clue, a), false);
}
assert.equal(game.countCharacters('画🖼'), 2);
console.log('通过 12 题的选图、定位、提示、裁剪、提交状态及字符计数检查');
