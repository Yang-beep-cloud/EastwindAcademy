# 校园 3D · 方块像素校园

在 Godot 4.7.2 中导入本目录的 `project.godot`。首次打开需要导入模型，完成后按 F5，选择「本地存档」进入校园。这个项目与仓库根目录下的 `godot/` 客户端独立运行，存档目录为 `EastwindAcademy/Campus3D`。本地漫游无需启动服务器。联机账号和语音服务依赖原型后端，未随本目录分发。

![六校区实机画面](tools/qa/six_campuses_third_person.png)

| 操作 | 键位 |
| --- | --- |
| 全图与步行切换 | M |
| 行走、奔跑、互动 | WASD 或方向键、Shift、E |
| 与人物交谈、参加楼前活动 | F 或点击交谈按钮 |
| 在投篮区准备、调整方向、投篮 | F、A / D、按住空格后松开 |
| 俯视与第三人称切换 | C |
| 第三人称环顾、缩放、回正 | 按住右键拖动或 J / L、滚轮、R |

在导览中搜索「樱花」或「梧桐」可查看步行路线。西区和中区通过肥西路连接，东区和中区通过隧道连接，其他校区可从校车站前往。

## 昼夜与 Windows 版

六个校区按北京时间渐变，05:15 开始天亮，17:00 进入黄昏，19:30 入夜。楼内窗光、车站、球场和校车过场随天色变化。上课、午休和深夜的路人会减少。

可按 [Windows 打包说明](tools/WINDOWS.md) 生成内嵌资源的 x64 程序和便携压缩包。加上 `--check` 会在发布版内逐区验证白天和夜间的光照。

## 校园生活

在地图上选择「本区人物」或搜索陈若禾，去东区学生公寓 230 接第一件委托。六校区的 218 个楼前互动点提供 22 类活动，36 位虚构人物有各自的问答。地图中的集章册可查看委托、相识记录和活动印章。

![学生公寓楼长和对话选项](tools/qa/npc_conversation.png)

沿路能遇到慢跑、背包上课、抱书赶路的同学。按 **M** 搜「教室」可找到 16 个自习入口。搜「篮球场」可导航到 18 块室外场地或 3 座体育馆。进馆后还需走到白色投篮圈附近才能开始训练。

![课间路口](tools/qa/npc_daily_spawn.png)

[教室自习](tools/qa/npc_daily_class.png) · [室外投篮](tools/qa/npc_daily_arc.png)

[玩法和维护说明](CAMPUS_LIFE.md) · [食堂点餐](tools/qa/npc_menu.png) · [体育馆训练](tools/qa/npc_court.png) · [集章册](tools/qa/npc_journal.png)

## 模型与画面

六校区沿用 218 个建筑实例和 1,783 株树的场景坐标。人物身高为游戏内 1.70 米。建筑以官方示意图为参考，未做现场测绘。角色、树木和校园构件的可编辑文件位于 `art/blender/voxel_campus/` 和 `art/blender/campus_spring/`。Godot 使用导出的 GLB，运行游戏无需安装 Blender。

[登录页](tools/qa/voxel_title.png) · [人物动作](tools/qa/native_student_pose_plate.png) · [走跑和转向](tools/qa/cherry_walk_run_turn.gif) · [樱花大道](tools/qa/east_yuquan_cherry_walk.png) · [梧桐道](tools/qa/east_tianshi_plane_walk.png)

## 验证

在本目录下执行。示例假定可以通过 `godot` 和 `blender` 调用对应程序。带 `--capture` 的命令需要图形环境，会在 `tools/qa/` 更新实机截图。

```sh
godot --headless --editor --import
godot --fixed-fps 60 res://tools/test_voxel_title.tscn
godot --fixed-fps 60 res://tools/test_blender_campuses.tscn
godot --fixed-fps 60 res://tools/test_blender_playable.tscn
godot --fixed-fps 60 res://tools/test_campus_life.tscn -- --capture
godot --fixed-fps 60 res://tools/test_campus_days.tscn -- --capture
godot --fixed-fps 60 res://tools/test_native_student.tscn -- --capture
godot --fixed-fps 60 res://tools/test_tree_avenues.tscn -- --capture
godot --fixed-fps 60 res://tools/test_six_campus_views.tscn -- --capture
blender --background --factory-startup --python-exit-code 1 --python tools/blender/check_package.py
```

模型脚本 `tools/blender/build_voxel_campus.py` 和 `tools/blender/build_spring_details.py` 可在 Blender 4.5.14 中重建人物、植被和附加构件。脚本会校验上次生成的源文件，遇到手工修改会中止，以保护编辑成果。

## 目录

| 路径 | 内容 |
|---|---|
| `data/reconstruction/` | 六校区逐栋描摹数据（`individual_rebuild/*.json`）、独立建模提案、校园清单与布局 |
| `data/blender_models/` | Blender 批次导出的场景描述（包围盒、出生点、逐栋层高） |
| `data/art_direction/` | 像素美术方向配置 |
| `assets/blender_campus/` | 各批次 GLB 模型库（单体与群组） |
| `art/blender/east_20261104/` | 东校区 Blender 源文件（`east_campus.blend`） |
| `art/web3d/` | **可拆解 3D 建筑查看器**（单文件 HTML，内联 three.js） |
| `tools/blender/` | Blender 建模脚本与像素化后处理 |
| `tools/web3d/` | 查看器模板 |
| `tools/*.py` | 描摹、审计、生成器脚本 |

## 早期建筑查看器

双击 `art/web3d/buildings_3d.html` 即可（离线可用，无需服务器）。覆盖六校区 **162 栋 / 286 个体块**，支持：

- 拆解滑块 0–100%：墙体按层抬升、窗户沿法线弹出、屋顶按各翼层数抬升
- 7 类构件单独显隐（基座 / 墙体 / 窗户 / 门 / 线脚 / 屋顶 / 屋顶设备）
- 悬停高亮构件、拖拽旋转、滚轮缩放、Shift 平移
- 像素模式（0.62 倍分辨率 + 最近邻放大）

## 重新生成

```sh
# Web 查看器（需要 three@0.128 的 build/three.min.js）
python tools/build_building_viewer.py

# Blender 批次（Blender 4.5）
blender.exe --background --factory-startup --python tools/blender/build_east_campus.py
python tools/blender/pixelize.py <in.png> <out.png>
```

## 数据口径

- 足迹来自官方参考图（斜视 3D 渲染）的**可见屋顶外轮廓描摹**，不是测绘数据；楼高按 `层数 × 3.4 m` 推算。
- 单位：`individual_rebuild` 的 footprint × 0.62 即米；面积直接为 m²。
- 地形与建筑均为教学演示用途的简化重建，不代表学校官方数据。
