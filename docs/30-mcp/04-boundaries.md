# 04 用法边界

本章写“能做什么、不能做什么、什么时候会出问题”。每条都给出处。标“推断”的需要在本机验证。

## 1. 成熟度与版本

| 事实 | 出处 |
|---|---|
| MCP 插件、ToolsetRegistry、各 Toolset 都是 **Experimental** | 各 `.uplugin` 的 `IsExperimentalVersion: true` |
| 代码来自 UE6 开发线的固定快照（“UE6 pin”） | `Engine/Extras/AgentTools/mcp/README.md`、`Plugins/Experimental/Toolsets/UE59-DISABLED.md` |
| 5.9 不包含的 toolset：CommonUI、CaptureManager、MetaHuman 系列、Fab、MassGameplay、CrashDiagnostics 等 | `UE59-DISABLED.md` |
| 文档和代码不一致：`UE59-DISABLED.md` 说 CommonUIToolset 不在 `AllToolsets` 里，但 `AllToolsets.uplugin:49-52` 列了它 | **已实测：CommonUIToolset 在 `list_toolsets` 中**（2026-12-13） |
| API 已有弃用项（`-StartModelContextProtocolServer`、`FModelContextProtocolServer::StartServer` 等） | `ModelContextProtocolServer.h:80-90` |

**结论**：可以用于内部工作流和工具链，但**不要把业务逻辑强耦合到具体的工具名和 schema 上**。每次升级引擎都要跑回归测试（05 章 CI 部分）。

## 2. 编辑器 vs 游戏进程 vs Commandlet

| 场景 | 能否用 MCP | 说明 |
|---|---|---|
| 编辑器 | ✅ 主场景 | 默认自动启动（Base ini） |
| `-game` / 打包的 Development 版本 | ⚠️ 可以手动开 | 核心模块是 Runtime 类型；需要 `-ModelContextProtocolStartServer -ModelContextProtocolPort=N`（LiveDebugView 的 skill 就是这么用的）。**Python toolset 不可用**；C++ toolset 需要 `AIRuntimeCallable` + manifest |
| Shipping | ❌ 不应该 | 插件是 `NoRedist`；LiveDebugViewMcp 明确拒绝 Shipping |
| Commandlet（cook 等） | 默认不启动 | 防止抢端口（`ModelContextProtocolSettings.cpp:52-60`）；需要的话显式加 `-ModelContextProtocolStartServer` |
| Headless / CI | ⚠️ | 推荐 `UnrealConsoleRuntime`（`-unrealconsole -nullrhi -mcp`）或 `-AgentMode`。注意：`-nullrhi` 下部分工具会崩溃或被跳过（`UE59-DISABLED.md` 提到 Sequencer 相关用例） |

**`NoRedist` 的含义**：这些插件不能随游戏发给玩家。任何依赖 MCP 的运行时功能都只能用在内部构建中。

## 3. 协议与客户端兼容性

- 只有 Streamable HTTP（POST）；**GET 返回 405，没有独立的 SSE 流**。旧版 session 只能在“正在流式返回的 tool call”期间收到 `tools/list_changed`。实际效果是：**新增或修改 toolset 后，客户端通常要手动重连**（Claude Code 里用 `/mcp`）。
- 未实现：prompts、logging、completion、sampling、elicitation、resource templates。依赖这些能力的客户端功能用不了。
- Tasks（长任务）需要 2026-07-28 协议，客户端还要声明 tasks 扩展；容量满了（8 个未完成任务）会**静默退化**为同步调用；`tasks/update` 实际上什么也不做。
- 2025-03-26 版本不在 UE 支持列表里（`ModelContextProtocolVersion.h:17-29`）。

## 4. 并发与线程

- **所有工具调用都在 Game Thread 上分发**。工具执行期间编辑器卡住；多个 agent 同时调用时实际上是排队执行。
- **服务器端没有超时**。一个死循环工具会卡住编辑器，只能靠客户端超时 + 手动处理。
- 有模态对话框或 SlowTask 时，`tools/call` 返回可重试错误。`FPlatformMisc::MessageBoxExt` 这类原生弹窗不在保护范围内。
- **一个编辑器对应一个端口**。第二个编辑器用同一端口会绑定失败（`ModelContextProtocolServer.cpp:648-659`）。proxy **不做**多编辑器发现。多实例时可以用 `%LOCALAPPDATA%\UnrealEngine\Instances\<pid>.json` 加上 `Engine/Extras/AgentTools/ue_instances.py connect` 来找端口。
- 引擎的 HTTPServer/MCP 自动化测试绑定**固定端口**（8888、15872–15885），同一时间只能有一棵引擎树在跑这些测试（`Engine/Extras/AgentTools/mcp/README.md`）。

## 5. 安全边界（最重要）

1. **没有认证。** 能连上 `127.0.0.1:<port>` 的任何本地进程都能调用所有工具。浏览器网页的访问由 Origin 校验挡住；本机其他程序挡不住。
2. **默认开启的能力很大（推断，待运行时验证）。** 下面三条加在一起，意味着一台装了 5.9 编辑器的开发机，默认就在 localhost 上暴露了“任意代码执行”：
   - `AllToolsets` 默认启用，会把 `EditorToolset` 一起拉进来，其中的 `execute_python` 原文是“arbitrary, unsandboxed Python”（`EditorToolset/Content/Python/editor_toolset/toolsets/python_scripting.py:610-638`），模式为 EXECUTE。
   - `AllToolsets` 还会拉进 `ShellToolset`（`RunShellCommand` 通过 PowerShell 执行任意命令，`ShellToolset.h:114`）和 `FileSystemToolset`（“Absolute native paths are unrestricted”，`FileSystemToolset.h:143`；另有 `DownloadUrl`）。
   - 再叠加 `bAutoStartServer=True`。
   - **引擎模块内置的 toolset，关插件也去不掉**（通过 `UE::Toolset::FToolsetRegistration` 注册）：
     - `Engine.ConsoleSubsystem.RunConsoleCommand`（Execute，`Engine/Source/Runtime/Engine/Private/Console/ConsoleSubsystem.h`）：可以执行控制台命令 `py "..."`（Python 插件注册的 Exec 命令），**等同于任意 Python**。只拦 `execute_python` 封不住代码执行。
     - `SourceControl.SourceControlHelpers`（`Engine/Source/Developer/SourceControl/Public/SourceControlHelpers.h:493` 起）：包括 `SubmitChangelist` / `SubmitChanges` / `Revert` / `DeleteBranch`（Execute）和 `Sync` / `CheckOut`（Write）。**agent 可以直接向 Perforce 提交**。
     - 其他通过 `FToolsetRegistration` 注册的：`SkeletalMeshEditorSubsystem`、`WorldPartitionEditorModule`、`LogSubsystem` 等（`grep -rl FToolsetRegistration Engine/Source`）。
   - 插件之间也会互相拉入：`MediaToolset` 依赖 `FileSystemToolset`，`AnimationAssistantToolset` 依赖 `EditorToolset`。所以只关 `AllToolsets` 并不够，**要在 L2 用名单兜底**（05 章）。
3. **accessMode 只是标注，不做强制。** Registry 不按 Read/Write/Execute 拦截任何调用；MCP 只是把它转成 `readOnlyHint`。是否放行由**客户端**决定（例如 Claude Code 的权限规则）。
4. **Tool Search 让客户端的权限粒度失效。** 所有 toolset 工具都通过同一个 `call_tool` 调用（01 章第 5 节）。
5. **把 bind 地址改成 `any`、往 `AdditionalAllowedOrigins` 里加条目**都会扩大攻击面（`ModelContextProtocolSettings.h:73`）。
6. **数据外发**：工具结果会进入 LLM 上下文。EULA 6(e) 要求确保 LLM 提供方不把这些数据用于训练（`ModelContextProtocolServer.cpp:700` 的启动警告）。`bDumpMediaToDisk` 写下的文件不会被自动清理。

## 6. 数据安全与可逆性

- Undo 由每个工具自己负责（框架不自动包事务）。引擎自带的通用属性修改 `UToolsetLibrary::SetObjectProperties` 有事务（`ToolsetLibrary.cpp:783`）；第三方或自己写的工具要逐个审查。
- 编辑器里的 Undo 只覆盖内存状态。**一旦工具保存了 package，或者调用了外部进程、文件系统，Undo 就救不回来了**，只能靠 VCS。
- AIAssistant（EDA）有沙箱、按会话的 agent undo、待审文件列表（`AIAssistantSandboxManager.h`、`AIAssistantAgentUndoManager.h`）。**这些机制只服务 AIAssistant 自己的流程，外部 MCP 客户端用不上。**
- `FSandboxLibrary`（基于 FileSandbox 插件）提供 Enter/GetChanges/Persist/Discard。可以拿来自己构建“先暂存再审核”的工具（`ToolsetRegistryEditor/Public/ToolsetRegistry/SandboxLibrary.h`）。

## 7. 上下文与成本

- 全部 toolset 加起来有几百个工具（仅 Blueprint 相关约 100 个，Niagara 约 57 个）。关掉 Tool Search 会让 schema 塞满上下文。UnrealCanvas 一个服务器的 schema 就约 21k tokens（`UnrealCanvasBridgeModule.cpp:2836-2860`）。
- Claude Code 自己也有 MCP Tool Search 和输出上限（`MAX_MCP_OUTPUT_TOKENS`）。截图、音频结果很占 token。

## 8. 已知文档与代码不一致（截至本机 5.9 树）

| 位置 | 问题 |
|---|---|
| `UE59-DISABLED.md` vs `AllToolsets.uplugin` | CommonUIToolset 是否包含，两处说法相反 |
| `LiveDebugView` skill / `ldv.py` | 引用的 `ConsoleToolset.ConsoleToolset` 在树里找不到对应的类 |
| `UnrealConsoleRuntime` skill | 引用的 `unreal-mcp` skill 不存在 |
| `UnrealInsightsMCP/Tests/README.md` | 路径写的是 `Restricted/NotForLicensees/...` |
| `ModelContextProtocolServer.cpp:642` vs `:657` | 一处说设置在 “Project Settings”，一处说在 “Editor Preferences”。实际在 **Editor Preferences**（per-user） |
