# UE 5.9 学习仓库（Game Dev + Engine Dev + MCP）

这是一个**独立的个人学习仓库**，与 `D:\workspace\UnrealEngine`（引擎源码 git 仓库）完全隔离：

- 本仓库路径：`D:\workspace\ue59-learning`，独立 `git init`，不是 UE 仓库的子模块或子目录。
- 文档中引用引擎代码一律用 **路径 + 行号**（相对 `D:\workspace\UnrealEngine`），不复制引擎源码。
- 示例代码（`examples/`）为本仓库原创，运行时依赖你本地的源码版引擎。

> **许可说明**：Unreal Engine 受 `D:\workspace\UnrealEngine\LICENSE.txt` 中的 EULA 约束；使用即视为同意其条款，并可能产生版税/席位费义务。
> 本仓库不包含引擎代码，但 MCP / ToolsetRegistry 等插件标记为 `NoRedist`（不可再分发），而示例依赖它们。
> **不要把本仓库推送到公开远端**；如需团队共享，请使用公司内部私有仓库，并以 EULA 第 3、4 节为准。

## 学习路线一览

| 轨道 | 目标 | 入口 |
|---|---|---|
| 0. 起步 | 编译好引擎、建第一个项目、熟悉编辑器 | [docs/00-start](docs/00-start/README.md) |
| 1. Game Dev | 掌握 Gameplay Framework、Blueprint/C++ 协作、常用系统 | [docs/10-game-dev](docs/10-game-dev/README.md) |
| 2. Engine Dev | 掌握 UBT/UHT、UObject、主循环、渲染、调试/性能工具 | [docs/20-engine-dev](docs/20-engine-dev/README.md) |
| 3. **MCP（重点）** | UE 5.9 MCP 架构、用法、边界、大团队管控 | [docs/30-mcp](docs/30-mcp/README.md) |

建议节奏（约 6 周，可并行）：见 [docs/00-start/roadmap.md](docs/00-start/roadmap.md)。

## 目录

```
docs/
  00-start/      环境、路线图、术语表
  10-game-dev/   游戏开发轨
  20-engine-dev/ 引擎开发轨
  30-mcp/        MCP 专题（架构 / 上手 / 写工具 / 边界 / 团队管控）
examples/
  McpLab/        纯 Blueprint+Python 的最小项目，含一个自定义 MCP toolset 插件
  claude-code/   团队用 Claude Code 配置模板（.mcp.json / settings / hooks）
scripts/         启动编辑器、MCP 冒烟测试等 PowerShell 脚本
notes/           个人学习笔记（自由记录）
```

## 状态

- 示例**尚未在本机实际运行验证**（写作时引擎正在编译）。引擎编译完成后，按
  [docs/30-mcp/02-quickstart.md](docs/30-mcp/02-quickstart.md) 的步骤验证，并在 `notes/` 记录结果。
