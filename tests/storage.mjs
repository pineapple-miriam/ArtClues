// 用内存 SQLite 检查业务 SQL 和写入顺序，不依赖模拟器。
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { DatabaseSync } from 'node:sqlite';

const database = new DatabaseSync(':memory:');
const adapter = {
  async executeSql(sql, args = []) {
    database.prepare(sql).run(...args);
  },
  async querySql(sql, args) {
    const rows = database.prepare(sql).all(...args).map(row => Object.values(row));
    let i = -1;
    const read = col => rows[i][col];
    return { goToNextRow: () => ++i < rows.length, getLong: read, getDouble: read, getString: read, close() {} };
  }
};
globalThis.relationalStore = { SecurityLevel: { S1: 1 }, getRdbStore: async () => adapter };
const source = ['model/Catalog', 'model/Game', 'data/ArtStore'].map(name =>
  readFileSync(new URL('../entry/src/main/ets/' + name + '.ets', import.meta.url), 'utf8')
    .replace(/^import .*$/gm, '')).join('\n');
const js = 'const $r = key => key;\n' + stripTypeScriptTypes(source);
const { store, choose, CLUES } = await import('data:text/javascript;base64,' + Buffer.from(js).toString('base64'));
await store.open({});
const clue = CLUES[0];
const draft = await store.resume(clue);
await assert.rejects(store.save(draft, clue));
choose(draft, clue.answer);
const first = store.save(draft);
draft.x = clue.centerX;
draft.y = clue.centerY;
draft.hints = 1;
await Promise.all([first, store.save(draft)]);
assert.equal((await store.resume(clue)).x, clue.centerX);
await Promise.all([store.save(draft, clue), store.save(draft, clue)]);
await store.save(draft);
assert.equal((await store.history()).length, 1);
assert.equal((await store.record(draft.id)).score, 90);
const replay = await store.resume(clue);
assert.notEqual(replay.id, draft.id);
assert.equal((await store.progress()).length, 2);
const id = clue.answer.id;
await store.favorite(id, true);
await store.note(id, '  初稿  ');
assert.equal((await store.entries(id))[0].note, '初稿');
await store.favorite(id, false);
await store.note(id, '修改一次');
assert.equal((await store.entries())[0].note, '修改一次');
await assert.rejects(store.note(id, '  '));
await assert.rejects(store.note(id, '字'.repeat(121)));
await store.note(id, '');
assert.equal((await store.entries()).length, 0);
database.close();
console.log('通过草稿、重复提交、重玩、收藏和笔记的内存 SQLite 检查');
