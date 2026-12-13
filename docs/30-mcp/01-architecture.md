# 01 架构

路径缩写：`MCP/` = `Engine/Plugins/Experimental/ModelContextProtocol/`，`TR/` = `Engine/Plugins/Experimental/ToolsetRegistry/`。

## 1. 模块

`MCP/ModelContextProtocol.uplugin`：FriendlyName "Unreal MCP"，`NoRedist: true`（第 8 行），`IsExperimentalVersion: true`（16），`EnabledByDefault: true`（18），依赖 `PlatformCrypto` 和 `ToolsetRegistry`。

| 模块 | 类型 | 职责 |
|---|---|---|
| `ModelContextProtocol` | Runtime | HTTP Server、Session、Tool/Resource 注册表、Tasks、Subscriptions、ToolsetRegistry 适配器、设置、分析 |
| `ModelContextProtocolEngine` | Runtime | Tool Search 开关的实时 provider、Engine Analytics 代理、`ModelContextProtocol.GenerateClientConfig` 命令、UTexture/USoundWave 结果辅助 |
| `ModelContextProtocolEditor` | Editor | 模态对话框泵（Modal Dialog Pump）、`unreal://editor/selection/actors` 资源、设置面板 UI、ToolHashMapping commandlet |
| `*Tests` ×3 | UncookedOnly/Editor | 自动化测试 |

核心模块是 **Runtime** 类型，说明设计上 `-game` 和打包进程也能挂 MCP（`MCP/Source/ModelContextProtocol/Private/ModelContextProtocolServer.cpp:47-51` 专门处理了 commandlet 和 `-game`）。但插件是 `NoRedist`，见 [04-boundaries.md](04-boundaries.md)。

## 2. 启动

- 模块 `StartupModule`：`MCP/Source/ModelContextProtocol/Private/ModelContextProtocolModule.cpp:296-318`。先初始化 ToolsetRegistry 适配器，再在 `OnPostEngineInit` 调用 `AutoStartServer()`。
- 是否自动启动：`ShouldAutoStartServer()`，见 `MCP/Source/ModelContextProtocol/Private/ModelContextProtocolSettings.cpp:34-63`。
  1. 命令行 `-ModelContextProtocolStartServer` → 一定启动
  2. 运行的是 commandlet → **不**自动启动（避免和编辑器抢端口）
  3. 否则看 `bAutoStartServer`
- **注意默认值的两层**：C++ 默认 `bAutoStartServer = false`（`MCP/Source/ModelContextProtocol/Public/ModelContextProtocolSettings.h:66-67`），但引擎配置 `Engine/Config/BaseEditorPerProjectUserSettings.ini:1024-1025` 把它设成了 `True`。**所以编辑器默认会自动起 MCP Server。** 团队管控必须知道这一点。

## 3. 传输与协议

- **Streamable HTTP + JSON-RPC 2.0**，基于引擎 `HTTPServer` 模块。引擎侧**没有 stdio**；stdio 只由 Go 写的 proxy 提供。
- 默认值：端口 `8000`、路径 `/mcp`、服务名 `unreal-mcp`，URL 为 `http://127.0.0.1:8000/mcp`（`MCP/Source/ModelContextProtocol/Public/ModelContextProtocol.h:20-28`）。
- 路由（`ModelContextProtocolServer.cpp:679-691`）：POST 承载所有 JSON-RPC；GET 固定返回 405，**没有独立的 SSE 推送流**；DELETE 结束 session；OPTIONS 用于 CORS。
- **绑定地址**：插件不设 bind 地址，用的是 HTTPServer 的默认值 `localhost`（`Engine/Source/Runtime/Online/HTTPServer/Private/HttpServerConfig.h:14`）。可以通过 Engine ini 的 `[HTTPServer.Listeners] DefaultBindAddress` 改成 `any`，**这会把一个没有认证的接口暴露到局域网，团队规范里应当禁止**。
- **Origin 校验**：没有 Origin 头的请求放行（非浏览器客户端）；有 Origin 头时只允许 localhost / 127.0.0.1 / [::1] 加上 `AdditionalAllowedOrigins`；否则返回 403（`ModelContextProtocolServer.cpp:115-210`）。这是防 DNS rebinding 的唯一屏障。
- **没有任何认证 / token**（插件源码中 grep 不到 authorization / bearer / oauth）。安全性完全依赖“只监听本机”。
- 协议版本（`MCP/Source/ModelContextProtocol/Public/ModelContextProtocolVersion.h:17-29`）：`2024-11-05`、`2025-06-18`、`2025-11-25`（基于 initialize 握手），以及 `2026-07-28`（无 session，每个请求携带元数据）。默认最高版本是 2026-07-28。

## 4. 能力（Capabilities）

| 能力 | 状态 |
|---|---|
| tools/list、tools/call、取消、list_changed | ✅ |
| resources/list、resources/read | ✅（编辑器内置资源：当前选中的 Actor） |
| subscriptions/listen（2026-07-28） | ✅ 最多 32 条流，15 秒心跳 |
| Tasks（长任务，2026-07-28 + 客户端声明 tasks 扩展） | ✅ 最多 8 个未完成任务，满了会**静默退化**成普通调用 |
| 分页 | ✅ 默认关闭（cvar `ModelContextProtocol.PaginationPageSize=0`） |
| prompts、logging、completion、resource templates、sampling、elicitation | ❌ 未实现 |
| `resources/subscribe`（旧版） | ❌ |

## 5. Tool Search（默认开启，影响很大）

`bEnableToolSearch = true`（`ModelContextProtocolSettings.h:82-83`）时，`tools/list` **只返回 4 个元工具**：
`list_toolsets` / `describe_toolsets` / `describe_tools` / `call_tool`（`MCP/Source/ModelContextProtocol/Private/ModelContextProtocolToolSearch.h`）。agent 先列出 toolset，再查看 schema，最后用 `call_tool` 调用。

影响：
- **上下文**：几十个 toolset、上百个工具不会一次性塞满上下文窗口。✅
- **权限粒度**：在 Claude Code 看来，所有 toolset 工具都是同一个 `mcp__unreal-mcp__call_tool`。**按工具名做 allow/deny 就失效了**，只能在 hook 里解析 `tool_input.tool_name` 来做细粒度控制，或者关掉 Tool Search（详见 05 章）。
- 直接用 `AddTool` 注册的工具仍然会出现在 `tools/list` 里。

关闭后（eager 模式），每个工具注册为 `Toolset.Tool` 形式的独立 MCP 工具，`readOnlyHint` 由 accessMode 推导（`ModelContextProtocolToolsetRegistryAdapter.cpp:50-62, 520-602`）。

## 6. 线程模型

- `tools/call` 在 **Game Thread** 上分发（`MCP/Source/ModelContextProtocol/Private/ModelContextProtocolToolInvocation.h:19` 有 `check(IsInGameThread())`）。HTTP 路由由 core ticker 驱动（`ModelContextProtocolServer.cpp:704-708`）。
- 工具可以在任意线程完成，结果会被调度回 Game Thread。
- 含义：**工具执行期间编辑器 UI 是卡住的**。同步的重活（比如批量导入）会让编辑器假死；长任务要写成异步（`RunAsync` 或 Python async tool），或者走 Tasks。
- **模态对话框 / SlowTask 期间**：`tools/call` 会返回“Not run … modal dialog / slow task”这样的可重试错误；`tools/list`、ping、tasks/* 仍然响应（`ModelContextProtocolServer.cpp:81-91, 364-374`）。负责这件事的是 `FModelContextProtocolModalDialogPump`，但它覆盖不到 `FPlatformMisc::MessageBoxExt` 弹出的对话框（`MCP/Source/ModelContextProtocolEditor/Private/ModelContextProtocolModalDialogPump.h:19`）。
- **服务器端没有工具执行超时**。超时由客户端决定（Claude Code 有 `MCP_TOOL_TIMEOUT` 等配置）。

## 7. Instructions（服务器下发给 agent 的“系统提示”）

在 `initialize` 时拼接以下来源（`ModelContextProtocolModule.cpp:181-194`）：代码中的 `OnGatherInstructions` → ToolsetRegistry 的说明 → **项目设置** `UModelContextProtocolProjectSettings::Instructions`（`config=Game, defaultconfig`，存在 `Config/DefaultGame.ini`，进 VCS）→ **个人设置** `Instructions`。
→ 这是团队统一 agent 行为的官方入口之一（05 章）。

## 8. 分析（Analytics）

每次 ToolCall / SessionStart / SessionEnd 都会上报。工具名只以 Blake3 哈希形式发送（`MCP/Source/ModelContextProtocol/Private/ModelContextProtocolAnalytics.cpp:22-27, 96-128`）。可用 cvar `ModelContextProtocol.EnableAnalytics=0` 关闭。
`ModelContextProtocolToolHashMapping` commandlet 用来生成“哈希 → 工具名”的解码表，**不是**用来生成稳定的工具名。

## 9. 周边程序

- **Go proxy** `MCP/Extras/Proxy/`（`unreal_mcp_proxy.exe`）：stdio ↔ HTTP 桥接。编辑器重启时客户端连接不断；编辑器没起时用缓存的工具目录应答。只支持 `.mcp.json` 格式（02 章、04 章）。
- **AgentTools** `Engine/Extras/AgentTools/`：`mcp/mcp_smoke.py`（标准库实现的 MCP 冒烟客户端）、Skills、日志/崩溃/Trace 分析脚本。
- 其他 MCP 相关插件：`LiveDebugViewMcp`、`Engine/Source/Programs/UnrealInsightsMCP`、`UnrealConsoleRuntime`、`UnrealCanvas*`、`AIAssistant`（详见 06 章）。
