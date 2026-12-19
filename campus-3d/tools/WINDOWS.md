# Windows 版打包

从工程根目录运行下面的命令。需要 Python 3、Godot 4.7.2 的控制台程序和对应的 Windows x86_64 导出模板。先用 Godot 导入一次项目，生成模型和贴图的导入设置。

```powershell
python tools/build_windows.py --engine C:/godot/Godot_v4.7.2-stable_win64_console.exe --check
```

默认将 Startrail.exe、中文使用说明和 Godot 组件声明放到工程旁边的 Windows 目录，压缩包为同级的 Startrail-Windows-x64.zip。可以用 `--out` 指定成品文件夹。程序内嵌资源，无需单独的 PCK。工具会先在临时目录构建，成功后替换同名文件。更新前请退出正在运行的游戏。

`--check` 会启动发布版，检查登录庭院和六校区的白天、夜间画面。需要图形设备，测试用内存中的模拟档案，不登录或写入玩家档案。纯构建机器可省略该参数。也可以让已导出的程序运行自检。

```powershell
.\Startrail.exe --log-file "$env:TEMP\startrail-check.log" -- --campus-check
```

日志以 `CAMPUS_CHECK PASS` 结束表示通过。添加 `--capture-check` 后会在程序旁写入东区昼夜截图，需要该目录的写入权限。

## 资源选择

精简工程从 scripts、scenes、assets、data 和项目入口收集运行文件。若工程中存在 `tools/windows_runtime.txt`，则按清单逐行复制工程内的相对路径。完整开发工程借此排除旧实验、草稿和过程报告。新增文件时请同步维护清单，包括资源的 .import 和脚本的 .uid。也可以用 `--layout` 指定精简工程或其他清单作为文件列表，文件内容仍取自当前工程。

打包保留当前工程的存档目录，移除编辑器插件和开发截图脚本，排除测试工程、构建日志和 Blender 源文件。用户存档、上传素材和后端服务均独立于发行包。
