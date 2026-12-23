import { common } from '@kit.AbilityKit';
import { relationalStore } from '@kit.ArkData';
import { Clue } from '../model/Catalog';
import { Attempt, canSubmit, countCharacters, IN_PROGRESS, NOTE_LIMIT, pointsFor } from '../model/Game';

export interface Entry {
  workId: number;
  favorite: boolean;
  note: string;
}

const FIELDS: string = 'id, clue, choice, x, y, hints, score, updated';

class ArtStore {
  private database?: relationalStore.RdbStore;
  private pending: Promise<void> = Promise.resolve();

  async open(context: common.UIAbilityContext): Promise<void> {
    if (this.database) {
      return;
    }
    const db = await relationalStore.getRdbStore(context, {
      name: 'art_clues.db', securityLevel: relationalStore.SecurityLevel.S1
    });
    await db.executeSql('CREATE TABLE IF NOT EXISTS attempts (' +
      'id INTEGER PRIMARY KEY AUTOINCREMENT, clue TEXT NOT NULL, choice INTEGER DEFAULT 0,' +
      'x REAL DEFAULT -1, y REAL DEFAULT -1, hints INTEGER DEFAULT 0, score INTEGER DEFAULT -1, updated INTEGER NOT NULL)');
    await db.executeSql('CREATE UNIQUE INDEX IF NOT EXISTS active_clue ON attempts(clue) WHERE score = -1');
    await db.executeSql('CREATE TABLE IF NOT EXISTS wall (' +
      "work INTEGER PRIMARY KEY, favorite INTEGER DEFAULT 0, note TEXT DEFAULT '', updated INTEGER DEFAULT 0)");
    await db.executeSql('CREATE TABLE IF NOT EXISTS museum (work INTEGER PRIMARY KEY, metadata TEXT NOT NULL)');
    this.database = db;
  }

  private db(): relationalStore.RdbStore {
    if (!this.database) {
      throw new Error('展厅尚未打开');
    }
    return this.database;
  }

  // 快速换画、连续落点和立即返回时，后一次读写须等前一次写完。
  private write(sql: string, values: relationalStore.ValueType[]): Promise<void> {
    const next = this.pending.then(() => this.db().executeSql(sql, values));
    this.pending = next.catch(() => {});
    return next;
  }

  private async attempts(where: string, args: relationalStore.ValueType[]): Promise<Attempt[]> {
    await this.pending;
    const cursor = await this.db().querySql('SELECT ' + FIELDS + ' FROM attempts ' + where +
      ' ORDER BY updated DESC, id DESC', args);
    const result: Attempt[] = [];
    try {
      while (cursor.goToNextRow()) {
        result.push({
          id: cursor.getLong(0), clueId: cursor.getString(1), choice: cursor.getLong(2),
          x: cursor.getDouble(3), y: cursor.getDouble(4), hints: cursor.getLong(5),
          score: cursor.getLong(6), updated: cursor.getLong(7)
        });
      }
      return result;
    } finally {
      cursor.close();
    }
  }

  async resume(clue: Clue): Promise<Attempt> {
    await this.write('INSERT OR IGNORE INTO attempts(clue,updated) VALUES(?,?)', [clue.id, Date.now()]);
    const rows = await this.attempts('WHERE clue=? AND score=-1', [clue.id]);
    if (rows.length === 0) {
      throw new Error('草稿不存在');
    }
    return rows[0];
  }

  async save(attempt: Attempt, submit?: Clue): Promise<void> {
    if (submit && !canSubmit(submit, attempt)) {
      throw new Error('请先选择作品并标记位置');
    }
    const score = submit ? pointsFor(submit, attempt).total : IN_PROGRESS;
    // 立即截取这一次操作的所有字段。提交后同一行不再接受写入，连点也不会新增成绩。
    await this.write('UPDATE attempts SET choice=?, x=?, y=?, hints=?, score=?, updated=? ' +
      'WHERE id=? AND clue=? AND score=-1',
      [attempt.choice, attempt.x, attempt.y, attempt.hints, score, Date.now(), attempt.id, attempt.clueId]);
  }

  progress(): Promise<Attempt[]> {
    return this.attempts('WHERE score=-1 OR id IN (SELECT MAX(id) FROM attempts WHERE score>=0 GROUP BY clue)', []);
  }

  history(): Promise<Attempt[]> {
    return this.attempts('WHERE score>=0', []);
  }

  async record(id: number): Promise<Attempt> {
    const rows = await this.attempts('WHERE id=? AND score>=0', [id]);
    if (!rows.length) {
      throw new Error('未找到本次成绩');
    }
    return rows[0];
  }

  async entries(workId?: number): Promise<Entry[]> {
    await this.pending;
    const filter = workId === undefined ? "favorite=1 OR note<>''" : 'work=?';
    const cursor = await this.db().querySql('SELECT work, favorite, note FROM wall WHERE ' +
      filter + ' ORDER BY updated DESC', workId === undefined ? [] : [workId]);
    const result: Entry[] = [];
    try {
      while (cursor.goToNextRow()) {
        result.push({ workId: cursor.getLong(0), favorite: cursor.getLong(1) === 1, note: cursor.getString(2) });
      }
      return result;
    } finally {
      cursor.close();
    }
  }

  async favorite(id: number, enabled: boolean): Promise<void> {
    await this.write('INSERT OR IGNORE INTO wall(work) VALUES(?)', [id]);
    await this.write('UPDATE wall SET favorite=?, updated=? WHERE work=?', [enabled ? 1 : 0, Date.now(), id]);
  }

  cache(id: number, metadata: string): Promise<void> {
    return this.write('INSERT OR REPLACE INTO museum(work,metadata) VALUES(?,?)', [id, metadata]);
  }

  async metadata(id: number): Promise<string> {
    await this.pending;
    const cursor = await this.db().querySql('SELECT metadata FROM museum WHERE work=?', [id]);
    try {
      return cursor.goToNextRow() ? cursor.getString(0) : '';
    } finally {
      cursor.close();
    }
  }

  async note(id: number, value: string): Promise<void> {
    const content = value.trim();
    if (countCharacters(content) > NOTE_LIMIT || (value !== '' && !content)) {
      throw new Error('笔记内容无效');
    }
    await this.write('INSERT OR IGNORE INTO wall(work) VALUES(?)', [id]);
    await this.write('UPDATE wall SET note=?, updated=? WHERE work=?', [content, Date.now(), id]);
  }
}

export const store: ArtStore = new ArtStore();
