// 用内存 SQLite 检查业务 SQL 和写入顺序，不依赖模拟器。
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { DatabaseSync } from 'node:sqlite';

// 每次测试从空库开始，建表、索引和更新语句都由实际存储类提供。
const database = new DatabaseSync(':memory:');
// 只适配存储层会用到的执行和查询方法，不模拟设备文件与权限。
const adapter = {
  async executeSql(sql, args = []) {
    database.prepare(sql).run(...args);
  },
  async querySql(sql, args) {
    // 保持查询字段的顺序，让按列号取值的逻辑与设备侧一致。
    const rows = database.prepare(sql).all(...args).map(row => Object.values(row));
    let i = -1;
    const read = col => rows[i][col];
    return { goToNextRow: () => ++i < rows.length, getLong: read, getDouble: read, getString: read, close() {} };
  }
};
// 用内存连接替换 ArkData 入口，保留真实的 open、resume 和 save 调用顺序。
globalThis.relationalStore = { SecurityLevel: { S1: 1 }, getRdbStore: async () => adapter };
// 加载应用中的定义和 SQL，避免另写一份近似的测试实现。
const source = ['model/Catalog', 'model/Game', 'data/ArtStore'].map(name =>
  readFileSync(new URL('../entry/src/main/ets/' + name + '.ets', import.meta.url), 'utf8')
    .replace(/^import .*$/gm, '')).join('\n');
const js = 'const $r = key => key;\n' + stripTypeScriptTypes(source);
const { store, choose, CLUES } = await import('data:text/javascript;base64,' + Buffer.from(js).toString('base64'));
await store.open({});
const clue = CLUES[0];
// 初次进入应得到草稿，尚未选画和落点时交卷会被拒绝。
const draft = await store.resume(clue);
await assert.rejects(store.save(draft, clue));
choose(draft, clue.answer);
// 第一笔选画尚未等待完成，就继续修改同一对象的落点与提示次数。
// 两次写入都完成后，续答应读到较新的坐标。
const first = store.save(draft);
draft.x = clue.centerX;
draft.y = clue.centerY;
draft.hints = 1;
await Promise.all([first, store.save(draft)]);
assert.equal((await store.resume(clue)).x, clue.centerX);
// 同时交卷两次，再模拟一次晚到的自动保存。
// 历史只能出现一条成绩，而且用过一次提示的满命中局应保持 90 分。
await Promise.all([store.save(draft, clue), store.save(draft, clue)]);
await store.save(draft);
assert.equal((await store.history()).length, 1);
assert.equal((await store.record(draft.id)).score, 90);
// 重玩创建新的局次，首页同时需要旧成绩和新草稿。
const replay = await store.resume(clue);
assert.notEqual(replay.id, draft.id);
assert.equal((await store.progress()).length, 2);
// 展墙按作品编号更新，取消收藏后仍可从笔记列表找到这幅画。
const id = clue.answer.id;
await store.favorite(id, true);
await store.note(id, '  初稿  ');
assert.equal((await store.entries(id))[0].note, '初稿');
await store.favorite(id, false);
await store.note(id, '修改一次');
assert.equal((await store.entries())[0].note, '修改一次');
// 校验纯空白和超长输入被拒绝，显式空串则执行删除。
// 此时收藏也已取消，所以展墙不再列出该作品。
await assert.rejects(store.note(id, '  '));
await assert.rejects(store.note(id, '字'.repeat(121)));
await store.note(id, '');
assert.equal((await store.entries()).length, 0);
database.close();
console.log('通过草稿、重复提交、重玩、收藏和笔记的内存 SQLite 检查');
