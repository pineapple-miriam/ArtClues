import { common } from '@kit.AbilityKit';
import { relationalStore } from '@kit.ArkData';
import { Clue } from '../model/Catalog';
import { Attempt, canSubmit, countCharacters, IN_PROGRESS, NOTE_LIMIT, pointsFor } from '../model/Game';

// 展墙条目以作品为单位，重复答题共用收藏状态和笔记。
// 答题次数和得分则保存在 attempts 中，两种数据的更新周期不同。
export interface Entry {
  workId: number;
  favorite: boolean;
  note: string;
}

// 查询结果按列号读取，调整字段顺序时需同步修改 attempts() 的映射。
const FIELDS: string = 'id, clue, choice, x, y, hints, score, updated';

// 页面通过共享实例访问本机关系库，所有写操作经同一队列提交。
class ArtStore {
  private database?: relationalStore.RdbStore;
  // pending 指向最后一次排队的写入，供随后发起的查询等待。
  private pending: Promise<void> = Promise.resolve();

  // 首页首次显示时初始化数据库，之后进入子页沿用已有连接。
  // 建表和索引逐项完成后才公布连接，避免页面访问未建好的表。
  async open(context: common.UIAbilityContext): Promise<void> {
    if (this.database) {
      return;
    }
    const db = await relationalStore.getRdbStore(context, {
      name: 'art_clues.db', securityLevel: relationalStore.SecurityLevel.S1
    });
    // 一局对应一行。只提供题目和时间即可建草稿，其他字段先用未答默认值。
    await db.executeSql('CREATE TABLE IF NOT EXISTS attempts (' +
      'id INTEGER PRIMARY KEY AUTOINCREMENT, clue TEXT NOT NULL, choice INTEGER DEFAULT 0,' +
      'x REAL DEFAULT -1, y REAL DEFAULT -1, hints INTEGER DEFAULT 0, score INTEGER DEFAULT -1, updated INTEGER NOT NULL)');
    // 部分唯一索引只约束未交卷行。同题可以保留多次成绩，但最多一份草稿。
    // 得分从 -1 变成 0 或正数后，该题就可创建下一局。
    await db.executeSql('CREATE UNIQUE INDEX IF NOT EXISTS active_clue ON attempts(clue) WHERE score = -1');
    // 收藏和笔记共用作品主键，修改其一时只更新对应列。
    await db.executeSql('CREATE TABLE IF NOT EXISTS wall (' +
      "work INTEGER PRIMARY KEY, favorite INTEGER DEFAULT 0, note TEXT DEFAULT '', updated INTEGER DEFAULT 0)");
    // 这里只保存馆方资料，较大的 JPEG 单独放在应用缓存目录。
    await db.executeSql('CREATE TABLE IF NOT EXISTS museum (work INTEGER PRIMARY KEY, metadata TEXT NOT NULL)');
    this.database = db;
  }

  // 必须先从入口页打开数据库，初始化失败时由页面提供重试。
  private db(): relationalStore.RdbStore {
    if (!this.database) {
      throw new Error('展厅尚未打开');
    }
    return this.database;
  }

  // 快速换画、连续落点和立即返回时，后一次读写须等前一次写完。
  private write(sql: string, values: relationalStore.ValueType[]): Promise<void> {
    const next = this.pending.then(() => this.db().executeSql(sql, values));
    // 对队列吞掉本次拒绝，使后续操作仍可执行。
    // 向调用方返回原始 Promise，当前页面仍可显示写入失败提示。
    this.pending = next.catch(() => {});
    return next;
  }

  // 查询条件由下方固定方法提供，题目和记录编号通过占位符绑定。
  // 先按更新时间倒序，同毫秒写入时再用自增主键确定先后。
  private async attempts(where: string, args: relationalStore.ValueType[]): Promise<Attempt[]> {
    await this.pending;
    const cursor = await this.db().querySql('SELECT ' + FIELDS + ' FROM attempts ' + where +
      ' ORDER BY updated DESC, id DESC', args);
    const result: Attempt[] = [];
    try {
      while (cursor.goToNextRow()) {
        // 将数据库字段转成页面使用的 Attempt，保留坐标的小数精度。
        result.push({
          id: cursor.getLong(0), clueId: cursor.getString(1), choice: cursor.getLong(2),
          x: cursor.getDouble(3), y: cursor.getDouble(4), hints: cursor.getLong(5),
          score: cursor.getLong(6), updated: cursor.getLong(7)
        });
      }
      return result;
    } finally {
      // 即使字段读取失败也要释放结果集，避免多次进出页面积累游标。
      cursor.close();
    }
  }

  // 插入时若已存在该题草稿，唯一索引使这次插入被忽略。
  // 随后按题号读取活动行，新开和续答走同一条路径。
  async resume(clue: Clue): Promise<Attempt> {
    await this.write('INSERT OR IGNORE INTO attempts(clue,updated) VALUES(?,?)', [clue.id, Date.now()]);
    const rows = await this.attempts('WHERE clue=? AND score=-1', [clue.id]);
    if (rows.length === 0) {
      throw new Error('草稿不存在');
    }
    return rows[0];
  }

  // 不传 submit 就只保存中间状态，可以暂时没有选画或落点。
  // 传入题目表示交卷，在入库前重新检查并计算总分，避免依赖界面显示值。
  async save(attempt: Attempt, submit?: Clue): Promise<void> {
    if (submit && !canSubmit(submit, attempt)) {
      throw new Error('请先选择作品并标记位置');
    }
    const score = submit ? pointsFor(submit, attempt).total : IN_PROGRESS;
    // 立即截取这一次操作的所有字段。提交后同一行不再接受写入，连点也不会新增成绩。
    // 记录号与题号同时匹配，旧页面即使延迟返回也不能改写下一局。
    await this.write('UPDATE attempts SET choice=?, x=?, y=?, hints=?, score=?, updated=? ' +
      'WHERE id=? AND clue=? AND score=-1',
      [attempt.choice, attempt.x, attempt.y, attempt.hints, score, Date.now(), attempt.id, attempt.clueId]);
  }

  // 首页需要所有草稿及各题最近一局成绩。MAX(id) 取最后一局而非最高分。
  // 同一题重玩时可以同时显示上次得分和继续入口。
  progress(): Promise<Attempt[]> {
    return this.attempts('WHERE score=-1 OR id IN (SELECT MAX(id) FROM attempts WHERE score>=0 GROUP BY clue)', []);
  }

  // 展墙展示每次已交卷的作答，零分也应保留。
  history(): Promise<Attempt[]> {
    return this.attempts('WHERE score>=0', []);
  }

  // 揭晓页按指定局次回读，重玩后打开旧记录仍可看到当时的落点。
  async record(id: number): Promise<Attempt> {
    const rows = await this.attempts('WHERE id=? AND score>=0', [id]);
    if (!rows.length) {
      throw new Error('未找到本次成绩');
    }
    return rows[0];
  }

  // 传编号用于详情页读取单幅作品，省略则列出有收藏或笔记的作品。
  // 取消收藏且删空笔记后，空行不再出现在展墙中。
  async entries(workId?: number): Promise<Entry[]> {
    await this.pending;
    const filter = workId === undefined ? "favorite=1 OR note<>''" : 'work=?';
    const cursor = await this.db().querySql('SELECT work, favorite, note FROM wall WHERE ' +
      filter + ' ORDER BY updated DESC', workId === undefined ? [] : [workId]);
    const result: Entry[] = [];
    try {
      while (cursor.goToNextRow()) {
        // 数据库存 0 或 1，组件使用布尔值，转换集中在读取处。
        result.push({ workId: cursor.getLong(0), favorite: cursor.getLong(1) === 1, note: cursor.getString(2) });
      }
      return result;
    } finally {
      cursor.close();
    }
  }

  // 首次收藏先补一行，已有笔记时保留原内容。
  async favorite(id: number, enabled: boolean): Promise<void> {
    await this.write('INSERT OR IGNORE INTO wall(work) VALUES(?)', [id]);
    await this.write('UPDATE wall SET favorite=?, updated=? WHERE work=?', [enabled ? 1 : 0, Date.now(), id]);
  }

  // 每幅作品只保留一份最近通过校验的馆方资料。
  cache(id: number, metadata: string): Promise<void> {
    return this.write('INSERT OR REPLACE INTO museum(work,metadata) VALUES(?,?)', [id, metadata]);
  }

  // 缓存未命中时返回空串，调用方据此跳过 JSON 解析。
  async metadata(id: number): Promise<string> {
    await this.pending;
    const cursor = await this.db().querySql('SELECT metadata FROM museum WHERE work=?', [id]);
    try {
      return cursor.goToNextRow() ? cursor.getString(0) : '';
    } finally {
      cursor.close();
    }
  }

  // 空串表示用户确认删除。全空白输入属于无效笔记，不能隐式删除。
  // 去掉首尾空白后再按统一的码点上限校验，防止绕过输入框限制。
  async note(id: number, value: string): Promise<void> {
    const content = value.trim();
    if (countCharacters(content) > NOTE_LIMIT || (value !== '' && !content)) {
      throw new Error('笔记内容无效');
    }
    await this.write('INSERT OR IGNORE INTO wall(work) VALUES(?)', [id]);
    // 删除时只清空 note 字段，已收藏的作品仍留在收藏列表。
    await this.write('UPDATE wall SET note=?, updated=? WHERE work=?', [content, Date.now(), id]);
  }
}

// 同一进程内首页、答题页和展墙共享写入顺序。
export const store: ArtStore = new ArtStore();
