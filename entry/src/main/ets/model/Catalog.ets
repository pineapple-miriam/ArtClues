// 馆藏目录是随应用发布的离线数据源，展厅、答题与图鉴共用。
// 用馆方 API 的数字 id 关联网络资料、图片文件和个人展墙。
// 一个作品只定义一次，关卡直接复用对象，防止题名和资源各自变化。
export interface Artwork {
  id: number;
  // title 是界面译名，original 用于英文检索和离线资料展示。
  title: string;
  original: string;
  artist: string;
  date: string;
  // accession 是馆方登记号，校验接口内容和拼接预期图片地址时用到。
  // 它与数字 id 含义不同，不能当作数值参加运算。
  accession: string;
  // image 指向包内完整画幅。ratio 按像素宽除以高计算，供取景和标记共用。
  image: Resource;
  ratio: number;
}

// 关卡用稳定的字符串 id 关联草稿，调整展厅顺序时无需迁移历史记录。
// name 用于列表，question 用于答题，discovery 在揭晓时解释细节。
export interface Clue {
  id: string;
  name: string;
  question: string;
  // 每题的正确作品必须在三个互异候选中恰好出现一次。
  // 候选数组决定 A、B、C 的显示次序，判分比较作品编号。
  answer: Artwork;
  choices: Artwork[];
  // 目标中心以左上角为原点，向右、向下为正方向。
  // 两个半径独立设置，既能描述细长的旗帜，也能描述扁平的船身。
  centerX: number;
  centerY: number;
  radiusX: number;
  radiusY: number;
  discovery: string;
}

// 主题只分组展示关卡，不保存用户完成情况。
// 已完成数由展厅按本机作答记录计算，重玩同题只计一次。
export interface Exhibition {
  name: string;
  subtitle: string;
  works: Clue[];
}

// 静物组三幅画都含器皿或食物，选图要辨别具体的质感。
// 登记号中的小数点是标识的一部分，须保留原始字符串。
const sweets: Artwork = {
  id: 150140, title: '甜点静物', original: 'Still Life with Sweets',
  artist: '胡安·范德哈门', date: '1622', accession: '1980.6',
  image: $r('app.media.art_150140'), ratio: 1263 / 750
};
// 《甜瓜静物》用作第一题的原图，杯壁反光位于画面右上区域。
const melon: Artwork = {
  id: 144496, title: '甜瓜静物', original: 'Still Life with Cantaloupe',
  artist: '威廉·梅森·布朗', date: '约 1880', accession: '1969.20',
  image: $r('app.media.art_144496'), ratio: 1161 / 893
};
const crayfish: Artwork = {
  id: 166510, title: '小龙虾、牡蛎与水果', original: 'Still-Life with Crayfish, Oysters, and Fruit',
  artist: '科内利斯·德·海姆', date: '17 世纪末至 18 世纪初', accession: '2008.290',
  image: $r('app.media.art_166510'), ratio: 1149 / 893
};
// 海岸组用近景人物区分相似的水面和船只。
// 三幅作品共用一组候选，正确选项的位置随题目变化。
const boston: Artwork = {
  id: 163456, title: '远望波士顿港', original: 'Harbor of Boston, with the City in the Distance',
  artist: '菲茨·亨利·莱恩', date: '约 1846–47', accession: '2004.35',
  image: $r('app.media.art_163456'), ratio: 900 / 555
};
const bordeaux: Artwork = {
  id: 153388, title: '从沙特龙码头看波尔多', original: 'View of Bordeaux, from the Quai des Chartrons',
  artist: '欧仁·布丹', date: '1874', accession: '1986.73',
  image: $r('app.media.art_153388'), ratio: 1263 / 761
};
// 莫奈的海岸图也用于首页封面。封面的填充裁剪不参与答题坐标计算。
const tide: Artwork = {
  id: 125234, title: '普尔维尔的退潮时分', original: 'Low Tide at Pourville, near Dieppe, 1882',
  artist: '克洛德·莫奈', date: '1882', accession: '1947.196',
  image: $r('app.media.art_125234'), ratio: 900 / 664
};
// 城市组把观察对象从水面移向桥顶和拱门，覆盖画面不同方位。
const amsterdam: Artwork = {
  id: 141166, title: '阿姆斯特丹绅士运河', original: 'Herengracht, Amsterdam',
  artist: '扬·韦纳茨', date: '约 1661', accession: '1964.419',
  image: $r('app.media.art_141166'), ratio: 750 / 613
};
const venice: Artwork = {
  id: 136274, title: '威尼斯的一座桥', original: 'A Bridge in Venice',
  artist: '莫里斯·普伦德加斯特', date: '1899', accession: '1960.164',
  image: $r('app.media.art_136274'), ratio: 1185 / 893
};
// 《鱼市》的中英文题名和作者可以分别检验图鉴的三种检索入口。
const market: Artwork = {
  id: 74228, title: '鱼市', original: 'Fishmarket',
  artist: '卡米耶·毕沙罗', date: '1902', accession: '2020.113',
  image: $r('app.media.art_74228'), ratio: 900 / 721
};
// 林间组包含竖幅作品，不能假定所有原图都比视窗宽。
// 取景算法依赖这里的真实比例，更新本地图时要同步核对尺寸。
const autumn: Artwork = {
  id: 172806, title: '秋日林间小径', original: 'Autumn, a Wood Path',
  artist: '桑福德·罗宾逊·吉福德', date: '1876', accession: '1922.220',
  image: $r('app.media.art_172806'), ratio: 745 / 893
};
const chopper: Artwork = {
  id: 139728, title: '伐木人', original: 'The Wood Chopper',
  artist: '乔治·英尼斯', date: '1849', accession: '1963.501',
  image: $r('app.media.art_139728'), ratio: 1080 / 893
};
const well: Artwork = {
  id: 150010, title: '路边的井', original: 'Well at the Side of a Road',
  artist: '阿道夫·阿皮安', date: '1860 年代', accession: '1980.227',
  image: $r('app.media.art_150010'), ratio: 1263 / 771
};

// 以下关卡共用完整图，初始局部与两档提示由 cropFor 在运行时生成。
// 坐标取自馆方完整原图，中心和判定半径均按原图宽高归一化。
const table: Clue[] = [
  // 杯中的窗位于 B 图。中心约在图宽的 74%、图高的 35%，可用于校验满分路径。
  // 反光呈纵向，纵半径取值比横半径大。
  {
    id: 'window', name: '杯中的窗', question: '哪只玻璃杯映出了窗格？',
    answer: melon, choices: [sweets, melon, crayfish],
    centerX: 0.742, centerY: 0.346, radiusX: 0.074, radiusY: 0.115,
    discovery: '杯壁上的两块亮斑里藏着细细的窗框。顺着它们的弧度看，暗色的玻璃一下子有了厚度。'
  },
  // 卷起的果皮靠近左边缘，放大观察范围时取景框会向画内移。
  {
    id: 'peel', name: '金色的卷边', question: '找出这条从果肉上垂下的果皮。',
    answer: crayfish, choices: [crayfish, sweets, melon],
    centerX: 0.118, centerY: 0.781, radiusX: 0.088, radiusY: 0.107,
    discovery: '柠檬皮拧成一圈，金黄的外皮和白色的内层轮流朝向你。旁边的虾须也越过了桌沿。'
  },
  // 核桃位于下方石台，目标范围集中在浅色果仁附近。
  {
    id: 'walnut', name: '壳里的秘密', question: '哪半枚核桃露出了浅色的果仁？',
    answer: sweets, choices: [crayfish, melon, sweets],
    centerX: 0.222, centerY: 0.831, radiusX: 0.059, radiusY: 0.09,
    discovery: '这半枚核桃正对着你。它旁边散落的碎壳和果仁，把视线从整齐的甜点引到了石台边缘。'
  }
];

// 海岸三题分别观察明暗、颜色与轮廓。
// 人物与背景的尺度差异较大，判定区按各自细节单独指定。
const shore: Clue[] = [
  {
    id: 'cliff', name: '崖下的旅人', question: '找出站在亮色崖壁下的三个人影。',
    answer: tide, choices: [bordeaux, boston, tide],
    centerX: 0.598, centerY: 0.558, radiusX: 0.064, radiusY: 0.086,
    discovery: '三道短短的深色笔触就勾出了人影。把他们和身后的峭壁放在一起看，海滩忽然变得很辽阔。'
  },
  // 船头靠近左下角，目标中心与取景框中心可能不同。
  // 提示只扩大视野，不改变答案区或定位得分。
  {
    id: 'oarsman', name: '一抹朱红', question: '装满木桶的船上，谁正俯下身子？',
    answer: boston, choices: [tide, boston, bordeaux],
    centerX: 0.083, centerY: 0.812, radiusX: 0.065, radiusY: 0.10,
    discovery: '船头的人弯着腰，红衣在灰蓝色水面上格外显眼。横着排开的木桶和远处的桅杆正好形成对照。'
  },
  // 小船横向排列，判定以乘客所在的船身为中心。
  {
    id: 'skiff', name: '穿过倒影', question: '找到挤在一条低矮小船上的乘客。',
    answer: bordeaux, choices: [bordeaux, tide, boston],
    centerX: 0.333, centerY: 0.796, radiusX: 0.077, radiusY: 0.089,
    discovery: '小船落在两组高桅船之间。船帮下的一抹暗色，把纵向的倒影截成了两段。'
  }
];

// 城市组三题覆盖右下、上部和左侧，便于检查横竖屏切换后的标记位置。
const city: Clue[] = [
  // 同一水面有两只天鹅，问句指定低头的一只，解说再引导比较。
  {
    id: 'swan', name: '桥前的白影', question: '找出运河里那只低着头的白天鹅。',
    answer: amsterdam, choices: [venice, amsterdam, market],
    centerX: 0.75, centerY: 0.865, radiusX: 0.056, radiusY: 0.052,
    discovery: '低头的白天鹅身边还有一只抬着头。暗色水面让这两处白笔触格外清晰，沿水面向后看就会遇见整排石桥桥洞。'
  },
  // 以旗面为目标，桥上的行人只在解说中作为观察参照。
  {
    id: 'tricolor', name: '桥上的风', question: '找到桥顶飘起的绿、白、红三色旗。',
    answer: venice, choices: [venice, market, amsterdam],
    centerX: 0.335, centerY: 0.177, radiusX: 0.067, radiusY: 0.102,
    discovery: '旗面从旗杆斜向左下方展开，红色在蓝天里格外鲜明。视线沿旗杆降下来，正好落在桥顶穿行的人群里。'
  },
  // 拱门附近色块密集，目标中心取门洞内的暗部。
  {
    id: 'archway', name: '鱼市入口', question: '找到人群涌入的那扇深色拱门。',
    answer: market, choices: [amsterdam, venice, market],
    centerX: 0.191, centerY: 0.7, radiusX: 0.063, radiusY: 0.071,
    discovery: '鱼市的拱门藏在画面左侧的浅色三角墙下。门内很暗，门外的人群用密集的短笔触画成，一眼能看出集市最拥挤的位置。'
  }
];

// 林间三题借亮斑、背心和石沿引导用户在复杂背景中定位。
const woodland: Clue[] = [
  // 亮斑接近竖幅下沿，裁剪时需保证目标可见且底部没有空白。
  {
    id: 'leaflit-path', name: '落叶里的光', question: '找出小径前方被阳光照亮的一片落叶。',
    answer: autumn, choices: [well, autumn, chopper],
    centerX: 0.578, centerY: 0.941, radiusX: 0.091, radiusY: 0.048,
    discovery: '画面下方的落叶很亮，小径往深处却渐渐没入褐色。亮斑和上方淡蓝的树隙把视线从脚下带到树林尽头。'
  },
  // 伐木人尺寸较小，点击判定在人物周围保留少量余量。
  {
    id: 'axe', name: '树下的伐木人', question: '找出草地上站着的红背心伐木人。',
    answer: chopper, choices: [autumn, well, chopper],
    centerX: 0.511, centerY: 0.789, radiusX: 0.043, radiusY: 0.061,
    discovery: '伐木人和坐着的同伴都很小，红背心和蓝衣却容易被看见。两个人的身高衬出了身后大树的体量。'
  },
  // 井边的长方形石槽与圆桶相邻，解说通过形状区分两者。
  {
    id: 'stone-trough', name: '井边的石槽', question: '找到井前那只边缘被照亮的长方形石槽。',
    answer: well, choices: [well, chopper, autumn],
    centerX: 0.636, centerY: 0.718, radiusX: 0.087, radiusY: 0.072,
    discovery: '浅色石沿包着深凹的槽口，井旁的木桶更圆、更暗。两种取水器具让这段幽静的路有了日常生活的痕迹。'
  }
];

// 首页按此顺序生成筛选按钮和展厅分组，组名也用作渲染键。
export const EXHIBITIONS: Exhibition[] = [
  { name: '桌上的微光', subtitle: '顺着玻璃、果皮与坚果的纹理找答案', works: table },
  { name: '潮水之间', subtitle: '在海岸与港口寻找画中人', works: shore },
  { name: '桥街之间', subtitle: '沿着城市的河道、拱桥和集市找线索', works: city },
  { name: '林间小路', subtitle: '在枝叶、树影和草地之间寻找细节', works: woodland }
];

// 连续答题和图鉴读取同一份平铺题单，顺序与上面的展厅一致。
// 增加题目时同步检查关卡 id 和答案作品 id 的唯一性，见 tests/game.mjs。
export const CLUES: Clue[] = table.concat(shore, city, woodland);

// 从首页进入答题或读取历史时，用题目编号还原线索。
export function findClue(id: string): Clue | undefined {
  return CLUES.find((clue: Clue) => clue.id === id);
}

// 从图鉴或展墙进入作品时只有馆藏编号，按答案反查对应题目。
// 当前每幅画仅作为一道题的答案，这样可避免回看时指向其他题。
export function findByWork(id: number): Clue | undefined {
  return CLUES.find((clue: Clue) => clue.answer.id === id);
}
