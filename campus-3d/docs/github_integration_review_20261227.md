# GitHub 玩法整合审查 · 2026-12-27

## 已合并

### Dialogue Manager

- 项目：[nathanhoad/godot_dialogue_manager](https://github.com/nathanhoad/godot_dialogue_manager)
- 版本提交：`e442efb740c7c210b6a589dafbb2ba2dfd81e599`
- 许可证：MIT，原始 `LICENSE` 保留在 `addons/dialogue_manager/LICENSE`
- 适配方式：完整保留 `addons/dialogue_manager`，加入 `DialogueManager` 自动加载和编辑器插件。每日委托公告面板通过 `create_resource_from_text()` 运行时解析一段数据驱动的分支对话入口。
- 兼容验证：Godot 4.7.2 headless editor scan 通过，运行时对话编译和取行测试通过。

这个插件只负责对话资源解析和运行时遍历。校园地图、角色、存档和互动仍由本项目脚本负责，避免外部插件接管地图状态。

## 参考后自行实现

### Campus Heartbeat

- 项目：[DongIY/cooldiglu](https://github.com/DongIY/cooldiglu)
- 检查内容：校园探索、NPC互动、时段推进、好感度、事件、CG和存档闭环。
- 处理决定：仓库当前没有根目录许可证文件，也没有清晰的代码再分发授权，因此没有复制其代码和素材。项目只吸收了玩法层面的公开结构，重新编写为 `campus_daily_contracts.gd` 和 `daily_contracts.json`。

### USTC Cloud Universe

- 项目：[bingbingchang/ustc-cloud-universe](https://github.com/bingbingchang/ustc-cloud-universe)
- 检查结果：截至本次审查，GitHub 克隆返回 `Repository not found`，无法取得可验证提交和许可证，未合并任何内容。

### 其他候选

- [QueenChristina/open-gd-rpg](https://github.com/QueenChristina/open-gd-rpg) 适合参考任务、背包和存档的通用 RPG 结构，本项目已有地点互动和本地存档闭环，所以没有引入整套场景。
- [zhangxben/metro-game](https://github.com/zhangxben/metro-game) 适合参考俯视角交互和状态系统，本项目的六校区导览、校车路线和第三人称镜头已经有更具体的实现，因此没有替换现有地图层。

## 本次玩法升级

- 新增每日三项校园委托，按北京时间每天刷新。
- 委托类型覆盖集章探索、NPC交谈、教学楼答题、真实篮球场投篮、跨校区乘车和第一教学楼物理实验。
- 进度只保存 JSON 安全字段，支持退出后继续。
- 投篮命中、跨校区抵达和实验完成会进入统一统计。
- 完成委托后领取星石和队伍经验，奖励不会重复领取。
- 主界面新增“今日委托”入口，面板可以直接导航到目标建筑、篮球场或当前校车站。

## 文件清单

- `scripts/world/campus_daily_contracts.gd`
- `scripts/world/campus_daily_contract_panel.gd`
- `data/campus_life/daily_contracts.json`
- `tools/test_daily_contracts.gd`
- `tools/qa/daily_contracts_test.log`
