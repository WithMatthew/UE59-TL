# 06 MCP 源码阅读路线（engine dev 视角）

MCP 插件是很好的“中等规模、分层清晰、测试完备”的 UE 插件范本。建议用 2–3 个晚上，按下面的顺序读。

## 第 1 晚：从启动到收到第一个请求

1. `Engine/Plugins/Experimental/ModelContextProtocol/ModelContextProtocol.uplugin`：模块类型和依赖
2. `Source/ModelContextProtocol/ModelContextProtocol.Build.cs`：Public/Private 依赖、平台条件宏 `WITH_MCP_PLATFORM_CRYPTO`
3. `Source/ModelContextProtocol/Private/ModelContextProtocolModule.cpp:296-328`：`StartupModule` → `AutoStartServer`
4. `Source/ModelContextProtocol/Private/ModelContextProtocolSettings.cpp:34-63`：`ShouldAutoStartServer`（命令行 > commandlet > 配置）
5. `Source/ModelContextProtocol/Private/ModelContextProtocolServer.cpp:640-710`：`StartListener`、路由绑定、ticker 注册
6. `Engine/Source/Runtime/Online/HTTPServer/`：`HttpServerConfig.h:14`（bind 地址）、`HttpListener.cpp`

**练习**：在 `ModelContextProtocolServer.cpp` 的 POST 处理函数上打断点，运行 `scripts/Test-Mcp.ps1`，观察调用栈。确认它运行在 Game Thread 上，以及是被谁 tick 起来的。

## 第 2 晚：一次 tools/call 的完整路径

1. `ModelContextProtocolServer.cpp:1392-1682`：`tools/call` → 查找工具 → 决定用 SSE 还是 JSON 返回（`:1506`）→ `RunAsync`（`:1667`）
2. `Private/ModelContextProtocolToolInvocation.h`：调用的生命周期
3. `Private/ModelContextProtocolToolSearch.cpp`：`call_tool` 如何把调用转发到 toolset
4. `Private/ModelContextProtocolToolsetRegistryAdapter.cpp:480-650`：MCP ↔ ToolsetRegistry 的桥接，`readOnlyHint` 的推导（`:48-62`）
5. `Engine/Plugins/Experimental/ToolsetRegistry/Source/ToolsetRegistry/Private/ToolsetRegistry/ToolsetRegistry.cpp`：`ExecuteTool`、`GIsRunningUnattendedScript`（`:52-82`）、名单过滤（`:134-137`）
6. `.../FunctionLibraryToolset.cpp`：UFunction → JSON schema、命名规则（`:498-537`）、权限隐藏（`:251-290`、`:430-436`）

**练习**：跟踪 `mcplab_toolset...count_actors_by_class` 从 HTTP 请求到 Python 函数，再到结果序列化的全过程，画成时序图写进 `notes/`。

## 第 3 晚：边角与鲁棒性

- `ModelContextProtocolEditor/Private/ModelContextProtocolModalDialogPump.cpp`：模态循环期间如何继续服务请求（Win32 `SetTimer`、Slate modal tick）
- `Private/ModelContextProtocolTasks.cpp`：长任务、容量限制、PlatformCrypto 生成任务 id
- `Private/ModelContextProtocolSubscriptions.cpp`：订阅流、心跳
- `Private/ModelContextProtocolVersion.cpp` 和 2026-07-28 的无 session 模式（`ModelContextProtocolServer.cpp:239-337`）
- 测试：`Source/ModelContextProtocolTests/Private/Tests/ModelContextProtocolServerTests.cpp`（看 Automation Spec 的写法）
- Go 侧：`Extras/Proxy/cmd/unreal_mcp_proxy/proxy.go`、`config.go`（stdio 桥接、目录缓存、`.mcp.json` 对账）；`Extras/Tests`（与参考 SDK 的协议对比）

## 延伸阅读（同一套机制的其他用法）

| 代码 | 看点 |
|---|---|
| `Engine/Plugins/Experimental/LiveDebugViewMcp` | 绕过 registry 直接 `AddTool`；运行时（非编辑器）MCP |
| `Engine/Plugins/Experimental/Toolsets/MCPClientToolset` | 反过来：UE 作为 MCP **客户端**接入外部服务器（SSE/HTTP/stdio、OAuth+PKCE），把外部工具变成 toolset |
| `Engine/Plugins/Experimental/AIAssistant` | 引擎内助手：EDA 网页模式（不走 MCP），或者外部 ACP agent 模式（Claude Code 通过 `claude-agent-acp`，会拿到本编辑器的 MCP URL） |
| `Engine/Source/Programs/UnrealInsightsMCP` | 独立程序形式的 stdio MCP 服务器，通过 daemon 加 token 做 IPC |
| `Engine/Plugins/Experimental/UnrealConsoleRuntime` | 无头编辑器宿主（CI/agent），`-mcp` 模式；修改类工具强制要求 Perforce |
| `Engine/Source/Runtime/Core/Private/Misc/AgentMode.cpp` | `-AgentMode` 的实现：给 agent 用的确定性运行约定 |
