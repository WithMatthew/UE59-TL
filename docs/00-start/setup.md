# 环境与第一个项目

本机约定：引擎源码在 `D:\workspace\UnrealEngine`（下文记作 `<Engine>`），分支 `5.9`。
该源码引擎已注册到 `HKCU\Software\Epic Games\Unreal Engine\Builds`（有一个 GUID 键指向 `D:/workspace/UnrealEngine`），所以引擎树外的项目也能找到它。

## 1. 编译引擎（源码版）

```bat
cd /d D:\workspace\UnrealEngine
Setup.bat                      :: 拉依赖（首次）
GenerateProjectFiles.bat       :: 生成 UE5.sln
:: 在 VS / Rider 中编译目标 UnrealEditor | Development Editor | Win64
```

要点：
- 同一棵引擎树同一时间**只能跑一个 UnrealBuildTool**。
- 编译产物：`<Engine>\Engine\Binaries\Win64\UnrealEditor.exe`，以及无 UI 版 `UnrealEditor-Cmd.exe`。
- 引擎自带的 agent 指南：`<Engine>\Engine\Extras\AgentTools\ProjectTemplate\AGENTS.md`（构建、headless 运行、`-AgentMode` 退出码），非常值得读一遍。

## 2. 建第一个项目

两种方式：
1. 启动 `UnrealEditor.exe`，在 Project Browser 选 **Games → Third Person**，C++ 或 Blueprint 都可以。建议放在 `D:\workspace\ue-projects\`，不要放进引擎树。
2. 直接用本仓库的 `examples/McpLab`（纯 Blueprint + Python，不需要编译项目代码）。

源码版引擎 + 引擎树外的项目：`.uproject` 的 `EngineAssociation` 应该是上面注册的 GUID。也可以右键 `.uproject` → *Switch Unreal Engine version*，或运行 `scripts/Set-EngineAssociation.ps1`。

## 3. 编辑器 1 小时速览（必做）

- 视口导航（右键 + WASD）、Outliner、Details、Content Browser
- 打开 `ThirdPersonCharacter` Blueprint，看 Event Graph 和 Components
- Play In Editor（PIE）、Simulate、`~` 控制台（`stat fps`、`stat unit`）
- Project Settings 与 Editor Preferences 的区别：项目级配置写进 `Config/Default*.ini`，进 VCS；个人级配置写进 `Saved/`，不进 VCS。这一点在 MCP 团队管控中很关键。

## 4. 常用命令行

```bat
:: 编辑器打开项目，并指定 MCP 端口（多编辑器并行时必须不同）
UnrealEditor.exe D:\path\McpLab.uproject -ModelContextProtocolPort=8111

:: 无窗口执行 Python 脚本（agent 友好）
UnrealEditor-Cmd.exe D:\path\McpLab.uproject -AgentMode -run=pythonscript -script=D:\path\x.py -ExitTimeout=600
```

`-AgentMode` 的退出码约定：0 ok / 1 error / 3 crash / 124 timeout / 125 no progress / 126 hang。
出处：`Engine/Extras/AgentTools/ProjectTemplate/AGENTS.md`。注意退出码为 0 不等于成功，还要读 `Saved/Logs/*.result.json`。
