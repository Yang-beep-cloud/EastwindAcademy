# 校园生活

在原生 3D 校园中按 **M** 打开全图，点「本区人物」，或直接搜陈若禾。选中地点，按 **M** 步行，沿青线来到东区学生公寓 230。按 **F** 或点击交谈按钮，选「有什么我能帮的？」接下委托，把保温桶还给东区食堂的周师傅。顺便打包一份饭，可以带回宿舍吃，也可以在对话中分给朋友。

全图的「本区建筑」会列出楼名前的活动。楼外按 **F** 可直接互动。**E** 优先触发附近的课程、校车、招募、隧道等原有地点，在没有旧事件时也能交谈。按 **Esc** 离开，按 **C** 切换视角。

- 绿色地图标记代表同学或工作人员。人物头上的感叹号表示可以接委托，菱形表示有东西可以交给对方。
- 地图的「集章册」可查看六校区进度、未送达物品、人物对话和分享记录，选择地点即可重新导航。跨区任务沿用实际步行段、隧道和校车。
- 图书馆一次借一本，可以跨校区还书。宿舍支持分楼保存自定义留言。
- 教学楼的题卡有答案解析，课外练习独立于正式课程进度。楼栋各有一枚印章，重玩会更新记录。人物、委托、菜品、活动与服务均属虚构，楼前位置采用游戏里的室外可达点，不代表实测入口。对缺少用途依据的建筑安排模型观察题。

## 课间和放学后

在六个校区的道路上可以遇到慢走、抱书或跑步的同学。走近后按 **F** 打招呼。楼前活动和投篮区优先响应。左上角显示北京时间和当前作息。课外每条行人路线平均每 4.6 到 5.6 米安排一人。楼前人物、教室里的师生和场上球员另计。

| 时段 | 北京时间 | 附近路人的目标上限 |
| --- | --- | --- |
| 上课 | 07:50–09:25、09:45–11:20、14:00–15:35、15:55–17:30 | 18 |
| 午休 | 12:30–13:30 | 13 |
| 夜间 | 23:00–次日 07:00 | 7 |
| 课外 | 其余时间，含课间 | 52 |

时段含起始分钟，结束时切换。游戏从周围 58 米内选择路人，保留已经走远但仍在镜头内的同学。上下课时，同学分批沿路走向不同的楼前，走出视野后才会被替换。因此附近人数会随道路和镜头变化，切换时可以暂时高于目标。固定人物和任务在夜间仍可互动。

## 昼夜与照明

登录庭院、六个校区、室内外球场、教室和校车过场共用北京时间。05:15–07:15 逐渐天亮，17:00–19:30 逐渐入夜，采用固定的春季作息。白天能看到太阳移动和树影变化。黄昏后，附近的建筑入口、车站和球场逐渐亮灯。22:00 后，亮着灯的窗户会逐渐减少。全图在夜间保留较高的环境亮度，方便看路。

在全图搜「教室」或「自习」，走到目标建筑按 **F**，选「进教室自习」。共有 16 个入口，使用相同的教室模型，板书和科目随地点变化。按 **C** 在全景和第三排座位间切换，按 **F** 和同学一起做笔记。少年班的自习笔记与投篮任务分开记录。

## 投篮训练

1. 按 **M** 搜「篮球场」。室外球场在东区 5 块、西区 3 块、南区 6 块、高新 4 块。橙色地图点指向一端，两端篮筐都能投。少年班的投篮任务可启动室外导航。
2. 也可以去中区综合体育馆、南区体育馆或高新体育馆，按 **F** 选「进馆打篮球」。用 **WASD** 走向篮下的白色虚线圈。北区可以坐校车去其他校区。
3. 到实地投篮区后按 **F** 准备。**A / D** 调方向，按住**空格**或蓄力按钮，松开投篮。站位决定参考力度，白色圈中心约 62%。球从手上飞出，由重力和篮板、篮圈碰撞决定落点，向下穿过篮圈才算命中。
4. 同一轮累计进三球完成训练，另记最长连中。室外东区、南区和高新区分别计入少年班、南区和高新对应场馆的印章。西区室外场保留篮筐纪录。按 **R** 重新选站位，室外会回到步行模式。**Esc** 返回校园。

室外篮筐以现有球架模型的位置和朝向为准，教室与馆内场景为游戏创作，未测绘室内布局。

## 美术和内容

| 文件 | 用途 |
| --- | --- |
| `data/campus_life/people.json` | 按楼栋 ID 绑定角色、衣饰、问答和六条委托 |
| `data/campus_life/activities.json` | 按名称和用途匹配活动，按楼栋配置菜单、藏书、节目和体育项目 |
| `data/campus_life/questions.json` | 同项目主分支 `content/questions.json` 的 120 道自编示例题。非校方题库 |
| `art/blender/campus_life/campus_visits.blend` | 可编辑门廊、标牌、头发、衣饰和道具，导出到 `assets/campus_life/` |
| `scripts/world/campus_neighbors.gd` | 加载 Blender 组件，控制人物停留、走动、挥手、运球和看书 |
| `data/campus_life/rooms.json` 和 `routines.json` | 楼栋与课程、进馆名单、行人路线和篮筐坐标 |
| `data/campus_life/traffic.json` 和 `scripts/world/campus_clock.gd` | 校园作息、各时段路人比例、跨日时间判断 |
| `art/blender/campus_days/campus_days.blend` | 教室、课桌、笔、篮球馆、投篮标记和篮架组件，导出到 `assets/campus_days/` |
| `scripts/world/campus_crowd.gd` 和 `campus_session.gd` | 路人和球员调度、室内场景、座位镜头与球场操作 |
| `scripts/world/campus_basket.gd` 和 `campus_ball_audio.gd` | 骨骼动作、投篮物理、投篮判定与实时合成的球场声音 |
| `scripts/world/campus_activities.gd` 与 `campus_conversation.gd` | 楼栋分类、答题、委托和互动界面，进度在当前本地档案的 `campus_journal` 中 |

## 维护和验证

命令从工程根目录运行，使用 Godot 4.7.2 和 Blender 4.5。安装 Shapely 2.1 或更高版本后可重新生成步行数据。仅改文案无需重建模型或路线。保留手工建模源文件的备份，生成器会拒绝覆盖已修改的源文件。

```sh
# 变更道路或碰撞时，先重建走廊和楼外点
python tools/build_campus_walk_graph.py
python tools/build_campus_visits.py
python tools/build_campus_routines.py
# 修改 Blender 生成脚本后重建可编辑模型
blender --background --factory-startup --python-exit-code 1 --python tools/blender/build_campus_visits.py
blender --background --factory-startup --python-exit-code 1 --python tools/blender/build_campus_days.py
# 导入，测量门框相对立面深度并验证
godot --headless --editor --import
godot --headless --script res://tools/fit_campus_visits.gd -- --write
godot --headless --script res://tools/fit_campus_visits.gd
godot --fixed-fps 60 res://tools/test_campus_life.tscn -- --capture
godot --fixed-fps 60 res://tools/test_campus_days.tscn -- --capture
godot --disable-vsync --fixed-fps 60 res://tools/test_campus_footfall.tscn -- --capture
godot --fixed-fps 60 res://tools/test_campus_clock.tscn -- --capture
godot --fixed-fps 60 res://tools/test_campus_directory.tscn
godot --fixed-fps 60 res://tools/test_blender_playable.tscn
```

生活测试使用内存档，逐栋测试从出生点和下车点到楼外位置的角色碰撞、活动完成、六条委托、每位 NPC 的追问以及存档 JSON 往返。加 `--capture` 时需图形环境，截图输出在 `tools/qa/npc_*.png`。
