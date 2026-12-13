# 6 周路线图

每周约 15–20 小时。三条轨道交错推进；MCP 从第 1 周起作为“探索工具”使用，第 4–6 周深入。

| 周 | Game Dev | Engine Dev | MCP | 产出（写进 `notes/`） |
|---|---|---|---|---|
| 1 | 编辑器基础、ThirdPerson 模板、Blueprint 入门 | 源码目录结构、编译流程（UBT）、调试器启动编辑器 | 跑通 Quickstart：Claude Code 连上编辑器、列出工具 | `week1.md`：模板里有哪些类/资产 |
| 2 | Gameplay Framework（GameMode/Pawn/Controller）、Enhanced Input | UObject 反射与 UHT、`UCLASS/UPROPERTY` 生成代码 | 阅读 MCP 架构文档，对照源码画调用链 | 一个 C++ + BP 混合的小玩法 |
| 3 | 组件化、Timer/Delegate、UMG UI、Gameplay Tags | 主循环与 Tick（`LaunchEngineLoop`→`UWorld::Tick`）、GC | 用现有 toolset 让 agent 做批量编辑（读多写少） | 主循环时序图 |
| 4 | 资产管线、关卡流送/World Partition、打包 | 渲染：RHI → RDG → Renderer，Nanite/Lumen 概览 | 写自己的 toolset（`examples/McpLab`），加读/写工具 | 自定义 toolset 可用 |
| 5 | GAS 或 StateTree（选一）、网络复制基础 | 性能：Unreal Insights、stat、Trace | 边界测试：并发编辑器、长任务、权限、失败恢复 | 边界测试报告 |
| 6 | 一个可打包的小 demo | 选一个子系统做深度源码阅读 + 小改动 | 团队管控方案：配置模板、权限分级、审计 | 团队 MCP 规范草案 |

## 学习方法

- 每周结束写一页笔记：**我现在能解释什么、还解释不了什么**。
- 读源码时用“问题驱动”：先提问（例如“`BeginPlay` 是谁调用的？”），再找调用栈。
- 用 agent 加速，但每个结论都回到源码 `path:line` 验证。这条也适用于本仓库的文档。
