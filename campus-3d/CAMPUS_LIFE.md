# 校园生活

在原生 3D 校园中按 **M** 打开全图，点「本区人物」，或直接搜陈若禾。选中地点，按 **M** 步行，沿青线来到东区学生公寓 230。按 **F** 或点击交谈按钮，选「有什么我能帮的？」接下委托，把保温桶还给东区食堂的周师傅。顺便打包一份饭，可以带回宿舍吃，也可以在对话中分给朋友。

全图的「本区建筑」会列出楼名前的活动。楼外按 **F** 可直接互动。**E** 优先触发附近的课程、校车、招募、隧道等原有地点，在没有旧事件时也能交谈。按 **Esc** 离开，按 **C** 切换视角。

- 绿色地图标记代表同学或工作人员。人物头上的感叹号表示可以接委托，菱形表示有东西可以交给对方。
- 地图的「集章册」可查看六校区进度、未送达物品、人物对话和分享记录，选择地点即可重新导航。跨区任务沿用实际步行段、隧道和校车。
- 图书馆一次借一本，可以跨校区还书。宿舍支持分楼保存自定义留言。在体育馆按空格或点按钮，让白线连续三次落进金色区域。
- 教学楼的题卡有答案解析，课外练习独立于正式课程进度。楼栋各有一枚印章，重玩会更新记录。人物、委托、菜品、活动与服务均属虚构，楼前位置采用游戏里的室外可达点，不代表实测入口。对缺少用途依据的建筑安排模型观察题。

## 美术和内容

| 文件 | 用途 |
| --- | --- |
| `data/campus_life/people.json` | 按楼栋 ID 绑定角色、衣饰、问答和六条委托 |
| `data/campus_life/activities.json` | 按名称和用途匹配活动，按楼栋配置菜单、藏书、节目和体育项目 |
| `data/campus_life/questions.json` | 同项目主分支 `content/questions.json` 的 120 道自编示例题。非校方题库 |
| `art/blender/campus_life/campus_visits.blend` | 可编辑门廊、标牌、头发、衣饰和道具，导出到 `assets/campus_life/` |
| `scripts/world/campus_neighbors.gd` | 加载 Blender 组件，控制人物停留、走动、挥手、运球和看书 |
| `scripts/world/campus_activities.gd` 与 `campus_conversation.gd` | 楼栋分类、答题、委托和互动界面，进度在当前本地档案的 `campus_journal` 中 |

## 维护和验证

命令从工程根目录运行，使用 Godot 4.7.2 和 Blender 4.5。安装 Shapely 2.1 或更高版本后可重新生成步行数据。仅改文案无需重建模型或路线。保留手工建模源文件的备份，生成器会拒绝覆盖已修改的源文件。

```sh
# 变更道路或碰撞时，先重建走廊和楼外点
python tools/build_campus_walk_graph.py
python tools/build_campus_visits.py
# 修改 Blender 生成脚本后重建可编辑模型
blender --background --factory-startup --python-exit-code 1 --python tools/blender/build_campus_visits.py
# 导入，测量门框相对立面深度并验证
godot --headless --editor --import
godot --headless --script res://tools/fit_campus_visits.gd -- --write
godot --headless --script res://tools/fit_campus_visits.gd
godot --fixed-fps 60 res://tools/test_campus_life.tscn -- --capture
godot --fixed-fps 60 res://tools/test_campus_directory.tscn
godot --fixed-fps 60 res://tools/test_blender_playable.tscn
```

生活测试使用内存档，逐栋测试从出生点和下车点到楼外位置的角色碰撞、活动完成、六条委托、每位 NPC 的追问以及存档 JSON 往返。加 `--capture` 时需图形环境，截图输出在 `tools/qa/npc_*.png`。
