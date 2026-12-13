# 30 MCP 专题（UE 5.9）

> 本专题只描述 `D:\workspace\UnrealEngine`（5.9 分支）里**实际存在的代码**。所有结论都给出 `path:line`；没有核实过的内容会标注“推断”或“待验证”。
> 树里有“UE6 pin”“pinned changelist”等字样，说明这批代码是从 UE6 开发线同步过来的 **Experimental** 功能，接口随时可能变化。

| 章节 | 内容 |
|---|---|
| [01-architecture.md](01-architecture.md) | 三层架构、传输与协议、线程模型、Tool Search |
| [02-quickstart.md](02-quickstart.md) | 用 Claude Code 连接编辑器，跑通第一次调用 |
| [03-writing-tools.md](03-writing-tools.md) | 写自己的 Toolset（Python / C++）和直接注册的 MCP Tool/Resource |
| [04-boundaries.md](04-boundaries.md) | 能做什么、不能做什么、坑在哪里 |
| [05-team-governance.md](05-team-governance.md) | 大团队管控：配置分层、权限分级、审计、CI、发布流程 |
| [06-source-reading.md](06-source-reading.md) | MCP 源码阅读路线（engine dev 视角） |

## 一句话心智模型

**UE 编辑器（也可以是游戏进程）内置了一个 HTTP 上的 MCP Server。它把 ToolsetRegistry 中注册的“Toolset”（用 C++/Python 写的、带反射 schema 的静态函数）暴露给外部 agent（例如 Claude Code）调用。** 外部 agent 不读写 `.uasset` 二进制文件，而是让编辑器自己执行操作。

```
Claude Code ──HTTP(JSON-RPC, Streamable HTTP)──► UE Editor: ModelContextProtocol 插件
   │ (可选) stdio ─► unreal_mcp_proxy.exe ─HTTP─►      │
                                                     ├─ 直接注册的 IModelContextProtocolTool / ResourceProvider
                                                     └─ ToolsetRegistry Adapter ──► ToolsetRegistry
                                                                                 ├─ Toolsets/*（约 45 个插件，C++/Python）
                                                                                 ├─ 项目自定义 Toolset
                                                                                 └─ Agent Skills（SKILL.md）
```
