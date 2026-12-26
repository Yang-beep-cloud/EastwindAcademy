# 中国科大校园实拍资料复核报告

更新时间为 2026-12-26。

## 本轮新增资料

工程清单 `data/reconstruction/external_reference_sources.json` 已登记 55 个来源，其中包含 26 个可直接打开的原图地址。运行时不会嵌入这些外部媒体，模型仍然使用项目内的原生 Blender 和 Godot 几何。

| 资料类型 | 主要覆盖 | 使用方式 |
| --- | --- | --- |
| [中国科大官方地图](https://map.ustc.edu.cn/) 与 [GIS](https://gis.ustc.edu.cn/) | 六个校区的建筑、道路、湖泊、树木符号 | 作为平面位置和数量的主依据 |
| [官方延时摄影](https://news.ustc.edu.cn/info/1014/70694.htm) | 东、中、西、高新整体轮廓和道路轴线 | 复核群体体量、光照和树冠连续性 |
| [官方云赏樱视频页](https://news.ustc.edu.cn/info/1014/78768.htm) | 樱花大道 | 复核春季树冠、道路宽度感和色彩 |
| [夏之科大](https://news.ustc.edu.cn/info/1013/26010.htm)、[秋之科大](https://news.ustc.edu.cn/info/1013/26012.htm)、[冬之科大](https://news.ustc.edu.cn/info/1013/26013.htm) | 四季树木和建筑明暗 | 复核树种轮廓、落叶层、冬季建筑边缘 |
| [官方地标建筑图集](https://news.ustc.edu.cn/info/1013/26120.htm) | 校门、地标入口和立面 | 复核入口构图、标识位置和人尺度 |
| [中国科大全景地图报道](https://news.ustc.edu.cn/info/1055/51921.htm) 及 [360 全景档案](https://vr.shouxi360.com/c/pNiHHxiHjPg.html) | 东、中、西区和历史地标 | 复核正背面连续性、道路衔接和湖岸关系 |
| [官方高新航拍](https://www.bilibili.com/video/BV1WX4y1x7c8/) 与 [高新区第一视角 Vlog](https://www.bilibili.com/video/BV1fD4y1B7h7/) | 高新校区 | 复核高新图书馆、体育馆、入口和湖面关系 |
| [中校区综合体育中心资料](https://www.sohu.com/a/433666504_183286) | 中校区综合体育中心 | 复核红色屋面、天窗、铝柱和训练馆灰色屋面 |
| [第一教学楼官方页面](https://business.ustc.edu.cn/2010/1214/c28419a526438/page.htm) | 第一教学楼 | 复核立面、入口和周边尺度 |
| [东区图书馆与第二教学楼连续走拍](https://www.bilibili.com/video/BV12Q4y1d7QB/) | 东区建筑正面、侧面和隐藏面 | 复核入口高度、楼间距和背面连续性 |
| [官方抖音科技周采访](https://www.douyin.com/video/7507587392343461177) | 校园活动和人流 | 复核活动交互、人群站位和科研场景 |
| [高新区先进技术研究院走拍](https://www.douyin.com/shipin/7310138606218381331) | 高新水面、湿地绿化和主入口 | 复核湖岸、桥、绿化密度和入口正面 |
| [中国科大官方优酷宣传片](http://v.youku.com/v_show/id_XNjYxNDY1OTQ4.html) 与 [校园 MV](http://v.youku.com/v_show/id_XNzM2ODk1NDEy.html) | 历史校园生活和地标顺序 | 只作为历史氛围和场景顺序交叉资料 |
| [中区外围步行丈量记录](https://www.sohu.com/a/419744006_120066303) | 东中区地下通道 | 补充隧道雕塑、历史长廊和东中西步行关系 |
| [中区学习中心建筑案例](https://www.iecwww.com/cases/article/2640) | 东中区地下通道上方和中区学习中心 | 补充三段箱涵、架空体量和地面连续通行关系 |
| [东区校园地图 PDF](https://faculty.ustc.edu.cn/yqliang/files/otherfiles/NTAG-1stProgram.pdf#page=9) | 东区隧道入口、金寨路和西区方向 | 补充东中区入口和道路顺序 |

## 建模优先级

1. 地图和 GIS 决定建筑、道路、水面和树木的平面位置。
2. 官方建筑页面和官方新闻决定独立建筑的立面构成、材料分区和层数。
3. 官方连续镜头决定入口、背面、树冠高度和人尺度。
4. 第三方抖音、B 站和优酷资料只用于补充视角和季节变化，出现冲突时以官方地图和官方建筑资料为准。
5. 商业航拍页面只登记为潜在高分辨率线索，未购买授权前不把画面或截图放入发行包。

## 当前覆盖与缺口

- 东区已经有老北门、少年班学院、第一教学楼、东区图书馆、第二教学楼、梧桐大道、樱花大道和连续走拍资料。
- 中区已经有综合体育中心的屋面、铝柱、训练馆和游泳馆功能资料。
- 西区已经有西区图书馆、学术交流空间和西区春季连续走拍资料。
- 高新区已经有图书教育中心、体育馆、湖面、湿地绿化、入口和官方航拍资料。
- 东中区地下通道已经改为三段箱涵结构表现，入口坡道、路面、侧墙、顶板接缝、雕塑壁龛和暖色展陈灯具均为独立几何。过场顺序是东区入口、下降坡道、历史长廊、雕塑展陈、校歌字幕和中区地面出场。
- 南区和北区目前主要依靠地图、GIS、全景报道和跨校区官方航拍。独立建筑的正背面近景仍然偏少，后续应优先补拍或寻找官方院系页面。
- 抖音的部分页面会显示自动文稿或用户评论，这些内容只作为线索，不能替代实测尺寸和官方图纸。

## GPS 对齐更新

- 中校区道路校正新增了 OpenStreetMap 的 GPS 图层，来源为 [中国科大中校区 OSM 要素](https://www.openstreetmap.org/way/298734692)。该图层包含 47 段道路、服务路、人行道和楼间通路，并转换到项目现有的原生 1280×760 建模坐标空间。
- [中国科大招生办食堂资料](https://zsb.ustc.edu.cn/sjms/list.htm) 说明桃李苑餐厅位于中区宿舍楼群西侧。这个关系被用作桃李苑建筑和西侧进出道路的语义锚点。
- 物理实验中心、学生公寓 1 至 4 号楼、5/6 号楼参考体以及桃李苑餐厅共 8 个独立建筑实例已经加入 GPS 中心点校准。每个建筑仍保留独立的本地几何和可编辑轮廓，校准只改变实例平移位置。
- 本轮进一步把中校区所有已建楼体、旧道路、边界、站点和入口转换到同一个 GPS 俯视坐标框架。8 个有 OSM 语义锚点的楼体在转换后再次吸附到 GPS 中心，其他楼体保持独立模型并使用同一仿射变换。
- 中校区树木不再使用旧的规则树列和随机绿地散布。运行时载入 `data/blender_models/tree_symbols/middle.json` 中的 163 个官方地图树木符号，按 `broadleaf`、`columnar` 和 `conifer` 选择树冠变体和高度，位置经过同一 GPS 仿射变换。
- OSM 道路先按中校区边界外扩 80 个场景单位裁切，再与转换后的跨校区连接合并。这样会保留校内道路、楼间服务路和必要出入口，同时避免把校园外的长距离道路完整绘进校区内部。
- 相关文件为 `data/reconstruction/gps_middle_alignment.json` 和 `tools/qa/build_gps_middle_alignment.py`。

### 本轮验证

- `BAKE middle error=0 buildings=14 parts=21 trees=163`
- `CAMPUS_WALK_ROUTES checks=591 errors=0 traced=242`
- `CAMPUS_TRANSIT_TEST checks=586 failed=0 bus_routes=18`
- `SIX_CAMPUS_VIEWS maps=6 checks=229 failures=0`
- `BLENDER_CAMPUSES_TEST checks=5089 failures=0`
- `BLENDER_PLAYABLE_TEST checks=91 failures=0`
- `CINEMATIC SUMMARY checks=37 failures=0`

## 权利与使用边界

本报告和工程清单只保留来源链接、建模笔记和核对结论。没有把受版权保护的视频、截图或网页瓦片复制进运行时资源。若后续要在宣传片、商店页面或发行包中使用原视频画面，需要分别取得平台内容作者或学校相关部门的授权。
