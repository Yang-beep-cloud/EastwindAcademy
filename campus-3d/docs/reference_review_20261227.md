# 六校区官方点位与建筑复核更新

更新时间为 2026-12-27。

## 本轮使用的官方在线资料

- [中国科大官方校园地图](https://map.ustc.edu.cn/) 继续作为道路、湖泊、建筑位置和植被符号的主参考。
- [中国科大智慧校园 GIS](https://gis.ustc.edu.cn/) 用于核对六个校区名称、图层分类和校园标注。
- [官方校车 POI 接口](https://map.ustc.edu.cn/japi/get_poi_by_sort_xq?sortcode=010013) 在本轮重新获取。2026-12-26 的快照写入 `data/reconstruction/public_pois_live_20261226.json` 和 `data/reconstruction/campus_inventory_live_20261226.json`。
- 官方地图前端通过 `album?t={timestamp}` 和 `action=getalbum` 请求校车点资料。本轮用 `https://map.ustc.edu.cn/album?t={timestamp} action=getalbum id={poi_id}` 复核了校车时刻表图片字段。图片只用于确认蓝色时刻表牌的视觉语义，运行时改用可编辑几何绘制。

## 六校区建筑清单更新

`campus_full.gd` 和 `native_campus_builder.gd` 现在优先加载 `campus_inventory_live_20261226.json`，旧清单仍然保留为离线回退。实时快照的官方 POI 数量如下。

| 校区 | 官方 POI | 独立建筑模型 | 说明 |
| --- | ---: | ---: | --- |
| 东校区 | 247 | 95 | POI 作为建筑身份、道路节点和教学点的语义核对 |
| 西校区 | 147 | 36 | 图书馆、教学楼、宿舍和体育设施继续使用独立轮廓 |
| 中校区 | 32 | 14 | GPS 仿射校准后的建筑和 163 个树木符号保持不变 |
| 北校区 | 27 | 25 | 以官方点位和斜视图继续做独立模型复核 |
| 南校区 | 74 | 28 | 新增实时 POI 后保留原有体育场和宿舍独立轮廓 |
| 高新校区 | 41 | 20 | 四栋偏离官方点位的建筑已经重新锚定 |

建筑几何仍然由 `data/reconstruction/individual_rebuild/*.json` 和 Blender 原生场景生成。官方 POI 是名称与附近位置证据，不能等同于测绘建筑边界。为防止把点位误当成轮廓，项目同时生成 `data/reconstruction/live_building_alignment_report_20261227.json`，记录模型中心与官方点位的复核距离。

## 东西区校车站修正

官方斜视地图中的东西区校车点分别落在道路转角和绿化环岛的路面节点，当前统一候车亭与这两处的道路关系不符。本轮改为独立的可编辑模型。

- 东区使用路面转角、低路缘、斑马线、让行标线和蓝色时刻表牌。
- 西区使用环岛路面、偏置绿化岛、环岛车道标线和蓝色时刻表牌。
- 北区和南区沿用道路侧停靠点模型，并同步记录官方照片字段。
- 东西区的视觉点位来自官方 POI，交互落脚点吸附到最近可行走道路节点。这样可以保持真实站点附近关系，也避免人物站在建筑或道路碰撞体上。

相关数据位于 `data/reconstruction/campus_transit.json` 和 `data/blender_models/campus_gameplay.json`。二维站点几何位于 `scripts/world/native_campus_props.gd`，三维站点几何位于 `scripts/world/campus_blender.gd`。

## 高新校区锚点修正

官方实时 POI 复核发现以下模型中心与地图标注存在明显偏离。

- 教工食堂 `p17995`
- 行政与师生服务中心 `p17993`
- 9-7 号楼学生公寓 `p18003`
- 9-5 号楼学生公寓 `p18001`

四个模型保留原有独立轮廓，只将几何整体移动到实时官方点位对应的俯视坐标，并记录在 `data/reconstruction/hightech_live_anchor_corrections_20261227.json`。移动后六个校区的对照报告没有超过人工复核阈值的建筑锚点。

## 回归结果

- `CAMPUS_TRANSIT_TEST checks=586 failed=0 bus_routes=18`
- `SIX_CAMPUS_VIEWS maps=6 checks=229 failures=0`
- `CAMPUS_WALK_ROUTES checks=591 errors=0 traced=242`
- `BLENDER_PLAYABLE_TEST checks=91 failures=0`
- `BLENDER_CAMPUSES_TEST checks=5089 failures=0`
- `BLENDER_INTEGRATION_TEST checks=146 failures=0`
- `FIELD_FIXTURES_TEST checks=634 failures=0`
- `TREE_AVENUES checks=161 failures=0 gpu=false`
- 六校区重新烘焙完成，东西区站点和四栋高新校区建筑已经进入最新原生场景。

## 使用边界

本轮下载的官方校车时刻表照片只作为参考资料保存，并设置为 Godot 忽略目录。运行时不嵌入官方照片、地图瓦片或第三方视频截图。建筑的正背面精度仍受公开斜视地图和 POI 点位粒度限制，后续若取得测绘图或授权实拍，可以继续把独立轮廓替换为实测轮廓。
