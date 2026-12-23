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

export const EXHIBITIONS: Exhibition[] = [
  { name: '桌上的微光', subtitle: '顺着玻璃、果皮与坚果的纹理找答案', works: table },
  { name: '潮水之间', subtitle: '在海岸与港口寻找画中人', works: shore }
];

export const CLUES: Clue[] = table.concat(shore);

export function findClue(id: string): Clue | undefined {
  return CLUES.find((clue: Clue) => clue.id === id);
}

export function findByWork(id: number): Clue | undefined {
  return CLUES.find((clue: Clue) => clue.answer.id === id);
}
