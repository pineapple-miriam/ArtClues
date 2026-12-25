# 画里找线索

一款用画面局部认画的 HarmonyOS 应用。先找出三张候选图中哪一张藏着线索，再在整幅画上标记它的位置。揭晓时从局部退回整幅画，点一下金圈，就能读到这处细节的解说。

四个主题共十二题。馆藏图随应用提供，第一次启动就可以离线答题。联网后展厅和作品详情从克利夫兰艺术博物馆获取作品资料与图片。

## 打开工程

1. 用 DevEco Studio 打开本仓库根目录，根目录下应能看到 `AppScope`、`entry` 和 `build-profile.json5`。
2. 使用 HarmonyOS 6.0.0（API 20）SDK，等待工程同步。工程使用 Stage 模型、ArkTS、ArkUI 和系统 Kit，无第三方运行依赖。
3. 选择 `entry` 和支持 API 20 的手机或平板目标，在 IDE 中运行。使用真机时在本机配置调试签名。签名、证书和本机 SDK 路径不进仓库。

已通过 DevEco 构建，并在本地模拟器验证安装启动、主题筛选、打开馆藏和在线下载馆方图片。其余操作可按下方设备复查表检查。

## 走一遍玩法

- **主题展厅**　点「玩法与计分」了解规则，可按主题筛选。选「桌上的微光」中的「杯中的窗」，查看画面局部。已答过的题目会列出上次成绩，也可直接继续上一次草稿。
- **馆藏图鉴**　从展厅点「浏览馆藏」，按作品名或画家搜索。查看作品资料、保存原图、收藏或写笔记。图鉴详情不显示答题落点和线索区域。
- **找线索**　选一幅候选图，在放大的原画上点一下。再次点击会移动橙点，换画会清除旧落点。扩大线索最多两次。选中原画得 60 分，在正确作品上点进目标椭圆再得 40 分，每次提示扣 10 分，最低 0 分。
- **揭晓与作品详情**　核对分项得分。选对画时用橙点对照金圈，选错画时只标正确区域。点击金圈或解说标题查看细节，保存原画、收藏或写笔记。可以直接开始下一题。
- **个人展墙**　「答题记录」可回看每一局。「收藏」和「笔记」按作品归档，一幅画对应一条笔记，最多 120 个 Unicode 码点。取消收藏不删除笔记。修改后需要点击保存，离开时会提醒未保存的改动。

## 源码导览

| 位置 | 用途 |
| --- | --- |
| [入口与权限](entry/src/main/module.json5) · [EntryAbility](entry/src/main/ets/entryability/EntryAbility.ets) | 加载展厅、声明设备类型和网络权限 |
| [Index](entry/src/main/ets/pages/Index.ets) · [Play](entry/src/main/ets/pages/Play.ets) | 导航、进度、自动存档和答案提交 |
| [Reveal](entry/src/main/ets/pages/Reveal.ets) · [Wall](entry/src/main/ets/pages/Wall.ets) | 作品揭晓、回看成绩、按收藏和笔记筛选 |
| [Collection](entry/src/main/ets/pages/Collection.ets) | 馆藏图鉴、搜索和作品详情入口 |
| [Catalog](entry/src/main/ets/model/Catalog.ets) · [Game](entry/src/main/ets/model/Game.ets) | 候选组合、原创问题、坐标、取景框和计分 |
| [Painting](entry/src/main/ets/components/Painting.ets) · [Notebook](entry/src/main/ets/components/Notebook.ets) | 取景与缩放、点位标记、解说热区和笔记编辑 |
| [ArtStore](entry/src/main/ets/data/ArtStore.ets) | RDB 存储和按序写入 |
| [Museum](entry/src/main/ets/data/Museum.ets) · [MuseumCaption](entry/src/main/ets/components/MuseumCaption.ets) | HTTPS 请求、JSON 校验、图像缓存、状态反馈和重试 |
| [Album](entry/src/main/ets/data/Album.ets) | 在系统保存控件临时授权后写入相册 |

### 导航与数据

- `Navigation` 以展厅为根。答题时传关卡 ID，交卷后用答题记录 ID 替换答题页，从展墙查看作品时传馆藏 ID。返回展厅或展墙时重新读库。
- `attempts` 对每题最多保留一个未交卷的草稿。选图、落点和提示都会保存。交卷在同一行写入最终成绩，只允许更新未完成记录。重玩使用新的记录 ID。
- `wall` 按馆藏 ID 保存收藏状态和笔记。删除笔记保留收藏。数据仅保存在本机，卸载或清除应用数据会丢失。
- `museum` 存馆藏 JSON，下载的作品图存放在应用缓存目录。资料和图片分别标明来源，图片服务器暂时不可达时仍可读取已经联网取得的馆方资料。

### 网络、权限与布局

- `ohos.permission.INTERNET` 用于请求馆方资料及图片。应用校验馆藏 ID、登记号、CC0 标志、图片地址、格式和宽高比。答题记录与私人笔记不随请求上传。[馆方开放接口](https://openaccess-api.clevelandart.org/api/docs)
- `ohos.permission.GET_NETWORK_INFO` 用于判断是否有默认网络。保存图片使用 [SaveButton](https://developer.huawei.com/consumer/cn/doc/HarmonyOS-Guides/photoaccesshelper-savebutton/) 与 PhotoAccessHelper，在用户主动点击并授权后写入无标记的原画。
- 展厅在 660 vp 处切换单双栏，答题和详情使用 720 vp。馆藏图鉴和个人展墙按各自容器宽度增减列数。落点按图像宽高的比例存储，切换布局时重新映射到当前画面。

首页封面下方或详情页点击「联网刷新」。模拟器使用电脑的网络。如果模拟器浏览器也打不开馆方页面，可先检查电脑连接，再查看模拟器扩展菜单中的网络设置。[华为模拟器网络说明](https://developer.huawei.com/consumer/cn/doc/HarmonyOS-Guides/ide-emulator-more-features/)

## 复查

可选的独立测试使用 Node.js 22.13+ 的内置模块，推荐 Node.js 24 或更高版本。在仓库根目录分别执行以下命令。

```sh
node tests/game.mjs
node tests/storage.mjs
```

第一项检查十二道题的裁剪范围、边界命中、三种画面宽度、计分和提交条件。第二项使用内存 SQLite 和轻量适配器检查原始业务 SQL、草稿、重复交卷、重玩、收藏与笔记。

| 设备复查操作 | 预期结果 |
| --- | --- |
| 首次离线打开，选图、落点并使用一次提示，关闭应用后重新进入 | 内置题可玩，原题保留落点和提示次数 |
| 「杯中的窗」选择 B，点在原画宽约 74%、高约 35% 的杯壁上 | 不用提示得 100 分，一次提示得 90 分，连点提交只新增一条成绩 |
| 选对但点在左上角，再重玩选错图 | 无提示时分别为 60 分、0 分，历史保留两次结果 |
| 旋转平板，切换候选，再返回展厅 | 旋转不移动相对落点，换图后需要重新定位，返回可续答 |
| 收藏并写笔记，返回展墙取消收藏，修改笔记后重启 | 收藏移除，笔记仍可单独打开，确认删除后笔记列表刷新 |
| 联网刷新后断网重开，再恢复网络刷新 | 分别展示资料和图片的来源，恢复网络后可更新 |
| 打开馆藏图鉴并搜索「毕沙罗」 | 结果保留《鱼市》，点开能看原画、收藏或写笔记 |
| 点击保存到相册，分别测试允许和取消 | 允许后可查看不带标记的原图，未授权时停留在作品页 |

## 图像与创意来源

图片来自 The Cleveland Museum of Art，使用馆方 Open Access 返回的 CC0 版本。中文题名为便于游戏展示所用的译名。每道题的取景、问题、候选顺序、目标区域和解说在本项目内编写。

| 主题 | 线索 | 作品与馆方页面 | API ID |
| --- | --- | --- | --- |
| 桌上的微光 | 杯中的窗 | [Still Life with Cantaloupe](https://www.clevelandart.org/art/1969.20) | 144496 |
| 桌上的微光 | 金色的卷边 | [Still-Life with Crayfish, Oysters, and Fruit](https://www.clevelandart.org/art/2008.290) | 166510 |
| 桌上的微光 | 壳里的秘密 | [Still Life with Sweets](https://www.clevelandart.org/art/1980.6) | 150140 |
| 潮水之间 | 崖下的旅人 | [Low Tide at Pourville, near Dieppe, 1882](https://www.clevelandart.org/art/1947.196) | 125234 |
| 潮水之间 | 一抹朱红 | [Harbor of Boston, with the City in the Distance](https://www.clevelandart.org/art/2004.35) | 163456 |
| 潮水之间 | 穿过倒影 | [View of Bordeaux, from the Quai des Chartrons](https://www.clevelandart.org/art/1986.73) | 153388 |
| 桥街之间 | 桥前的白影 | [Herengracht, Amsterdam](https://www.clevelandart.org/art/1964.419) | 141166 |
| 桥街之间 | 桥上的风 | [A Bridge in Venice](https://www.clevelandart.org/art/1960.164) | 136274 |
| 桥街之间 | 鱼市入口 | [Fishmarket](https://www.clevelandart.org/art/2020.113) | 74228 |
| 林间小路 | 落叶里的光 | [Autumn, a Wood Path](https://www.clevelandart.org/art/1922.220) | 172806 |
| 林间小路 | 树下的伐木人 | [The Wood Chopper](https://www.clevelandart.org/art/1963.501) | 139728 |
| 林间小路 | 井边的石槽 | [Well at the Side of a Road](https://www.clevelandart.org/art/1980.227) | 150010 |

观察解谜的灵感来自 [ArtLens Puzzles](https://www.clevelandart.org/artlens-puzzles)，局部点击解说参考[索恩博物馆教学活动](https://www.soane.org/sites/default/files/2026-05/Explore%20An%20Election%20-%20Teacher%20Information%20Pack%20-%20Final%20%283%29.pdf#page=3)，宽屏并排展示参考 [Rijksmuseum 在线馆藏](https://www.rijksmuseum.nl/en/about-collection-online)。

[查看分阶段提交记录](https://github.com/pineapple-miriam/ArtClues/commits/main/)
