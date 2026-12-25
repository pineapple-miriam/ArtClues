export interface Artwork {
  id: number;
  title: string;
  original: string;
  artist: string;
  date: string;
  accession: string;
  image: Resource;
  ratio: number;
}

export interface Clue {
  id: string;
  name: string;
  question: string;
  answer: Artwork;
  choices: Artwork[];
  centerX: number;
  centerY: number;
  radiusX: number;
  radiusY: number;
  discovery: string;
}

export interface Exhibition {
  name: string;
  subtitle: string;
  works: Clue[];
}

const sweets: Artwork = {
  id: 150140, title: '甜点静物', original: 'Still Life with Sweets',
  artist: '胡安·范德哈门', date: '1622', accession: '1980.6',
  image: $r('app.media.art_150140'), ratio: 1263 / 750
};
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
const tide: Artwork = {
  id: 125234, title: '普尔维尔的退潮时分', original: 'Low Tide at Pourville, near Dieppe, 1882',
  artist: '克洛德·莫奈', date: '1882', accession: '1947.196',
  image: $r('app.media.art_125234'), ratio: 900 / 664
};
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
const market: Artwork = {
  id: 74228, title: '鱼市', original: 'Fishmarket',
  artist: '卡米耶·毕沙罗', date: '1902', accession: '2020.113',
  image: $r('app.media.art_74228'), ratio: 900 / 721
};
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

// 坐标取自馆方完整原图，中心和判定半径均按原图宽高归一化。
const table: Clue[] = [
  {
    id: 'window', name: '杯中的窗', question: '哪只玻璃杯映出了窗格？',
    answer: melon, choices: [sweets, melon, crayfish],
    centerX: 0.742, centerY: 0.346, radiusX: 0.074, radiusY: 0.115,
    discovery: '杯壁上的两块亮斑里藏着细细的窗框。顺着它们的弧度看，暗色的玻璃一下子有了厚度。'
  },
  {
    id: 'peel', name: '金色的卷边', question: '找出这条从果肉上垂下的果皮。',
    answer: crayfish, choices: [crayfish, sweets, melon],
    centerX: 0.118, centerY: 0.781, radiusX: 0.088, radiusY: 0.107,
    discovery: '柠檬皮拧成一圈，金黄的外皮和白色的内层轮流朝向你。旁边的虾须也越过了桌沿。'
  },
  {
    id: 'walnut', name: '壳里的秘密', question: '哪半枚核桃露出了浅色的果仁？',
    answer: sweets, choices: [crayfish, melon, sweets],
    centerX: 0.222, centerY: 0.831, radiusX: 0.059, radiusY: 0.09,
    discovery: '这半枚核桃正对着你。它旁边散落的碎壳和果仁，把视线从整齐的甜点引到了石台边缘。'
  }
];

const shore: Clue[] = [
  {
    id: 'cliff', name: '崖下的旅人', question: '找出站在亮色崖壁下的三个人影。',
    answer: tide, choices: [bordeaux, boston, tide],
    centerX: 0.598, centerY: 0.558, radiusX: 0.064, radiusY: 0.086,
    discovery: '三道短短的深色笔触就勾出了人影。把他们和身后的峭壁放在一起看，海滩忽然变得很辽阔。'
  },
  {
    id: 'oarsman', name: '一抹朱红', question: '装满木桶的船上，谁正俯下身子？',
    answer: boston, choices: [tide, boston, bordeaux],
    centerX: 0.083, centerY: 0.812, radiusX: 0.065, radiusY: 0.10,
    discovery: '船头的人弯着腰，红衣在灰蓝色水面上格外显眼。横着排开的木桶和远处的桅杆正好形成对照。'
  },
  {
    id: 'skiff', name: '穿过倒影', question: '找到挤在一条低矮小船上的乘客。',
    answer: bordeaux, choices: [bordeaux, tide, boston],
    centerX: 0.333, centerY: 0.796, radiusX: 0.077, radiusY: 0.089,
    discovery: '小船落在两组高桅船之间。船帮下的一抹暗色，把纵向的倒影截成了两段。'
  }
];

const city: Clue[] = [
  {
    id: 'swan', name: '桥前的白影', question: '找出运河里那只低着头的白天鹅。',
    answer: amsterdam, choices: [venice, amsterdam, market],
    centerX: 0.75, centerY: 0.865, radiusX: 0.056, radiusY: 0.052,
    discovery: '低头的白天鹅身边还有一只抬着头。暗色水面让这两处白笔触格外清晰，沿水面向后看就会遇见整排石桥桥洞。'
  },
  {
    id: 'tricolor', name: '桥上的风', question: '找到桥顶飘起的绿、白、红三色旗。',
    answer: venice, choices: [venice, market, amsterdam],
    centerX: 0.335, centerY: 0.177, radiusX: 0.067, radiusY: 0.102,
    discovery: '旗面从旗杆斜向左下方展开，红色在蓝天里格外鲜明。视线沿旗杆降下来，正好落在桥顶穿行的人群里。'
  },
  {
    id: 'archway', name: '鱼市入口', question: '找到人群涌入的那扇深色拱门。',
    answer: market, choices: [amsterdam, venice, market],
    centerX: 0.191, centerY: 0.7, radiusX: 0.063, radiusY: 0.071,
    discovery: '鱼市的拱门藏在画面左侧的浅色三角墙下。门内很暗，门外的人群用密集的短笔触画成，一眼能看出集市最拥挤的位置。'
  }
];

const woodland: Clue[] = [
  {
    id: 'leaflit-path', name: '落叶里的光', question: '找出小径前方被阳光照亮的一片落叶。',
    answer: autumn, choices: [well, autumn, chopper],
    centerX: 0.578, centerY: 0.941, radiusX: 0.091, radiusY: 0.048,
    discovery: '画面下方的落叶很亮，小径往深处却渐渐没入褐色。亮斑和上方淡蓝的树隙把视线从脚下带到树林尽头。'
  },
  {
    id: 'axe', name: '树下的伐木人', question: '找出草地上站着的红背心伐木人。',
    answer: chopper, choices: [autumn, well, chopper],
    centerX: 0.511, centerY: 0.789, radiusX: 0.043, radiusY: 0.061,
    discovery: '伐木人和坐着的同伴都很小，红背心和蓝衣却容易被看见。两个人的身高衬出了身后大树的体量。'
  },
  {
    id: 'stone-trough', name: '井边的石槽', question: '找到井前那只边缘被照亮的长方形石槽。',
    answer: well, choices: [well, chopper, autumn],
    centerX: 0.636, centerY: 0.718, radiusX: 0.087, radiusY: 0.072,
    discovery: '浅色石沿包着深凹的槽口，井旁的木桶更圆、更暗。两种取水器具让这段幽静的路有了日常生活的痕迹。'
  }
];

export const EXHIBITIONS: Exhibition[] = [
  { name: '桌上的微光', subtitle: '顺着玻璃、果皮与坚果的纹理找答案', works: table },
  { name: '潮水之间', subtitle: '在海岸与港口寻找画中人', works: shore },
  { name: '桥街之间', subtitle: '沿着城市的河道、拱桥和集市找线索', works: city },
  { name: '林间小路', subtitle: '在枝叶、树影和草地之间寻找细节', works: woodland }
];

export const CLUES: Clue[] = table.concat(shore, city, woodland);

export function findClue(id: string): Clue | undefined {
  return CLUES.find((clue: Clue) => clue.id === id);
}

export function findByWork(id: number): Clue | undefined {
  return CLUES.find((clue: Clue) => clue.answer.id === id);
}
