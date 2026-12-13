# 05 大团队管控

目标：让几十到几百人的团队**安全、可预期、可审计**地用 agent 驱动 UE 编辑器，同时不把效率管死。

## 0. 先认清默认状态（5.9 开箱）

| 默认 | 风险 | 出处 |
|---|---|---|
| 编辑器自动启动 MCP（localhost，**无认证**） | 本机任意进程都能调用工具 | `Engine/Config/BaseEditorPerProjectUserSettings.ini:1024-1025`；01 章 |
| `AllToolsets` 默认启用，拉进 EditorToolset（含 `execute_python`）、ShellToolset、FileSystemToolset 等 | 任意代码、命令、文件执行 | `AllToolsets.uplugin`；04 章第 5 节 |
| accessMode 只是标注，不做强制 | 漏标的工具 = EXECUTE，而且不会被拦 | `ToolAccessMode.h`、`ToolsetDefinition.h:25-28` |
| 引擎模块内置 toolset：`Engine.ConsoleSubsystem.RunConsoleCommand`（可执行 `py`）、`SourceControl.SourceControlHelpers.Submit*` | 关插件去不掉；可执行代码、可提交 VCS | `ConsoleSubsystem.h`、`SourceControlHelpers.h`；04 章第 5 节 |
| Tool Search 开启 | 客户端只能看到 `call_tool` 一个入口 | `ModelContextProtocolSettings.h:82-83` |
| MCP 设置是 per-user | 项目里只能下发默认值，个人可以覆盖 | `ModelContextProtocolSettings.h:33` |
| Analytics 默认开启 | 工具名以哈希形式上报给 Epic | `ModelContextProtocolAnalytics.cpp` |

> 以上“默认启用链”最初是按插件依赖规则推断的。**2026-12-13 已实测确认**：一个只启用 4 个插件的项目，编辑器日志里挂载了 AllToolsets、EditorToolset、ShellToolset、FileSystemToolset、MCPClientToolset、MediaToolset、AIAssistant；加上 `BlockedNames` 后，这些危险工具都从 `list_toolsets` 中消失（详见 `notes/open-questions.md`）。团队推广前仍应在干净的模板项目上采集一次出厂基线。

## 1. 纵深防御：六层

```
L1 引擎插件       .uproject 关掉 AllToolsets，按需启用 toolset               ← 能力不存在 = 最强
L2 Registry 名单   DefaultGame.ini: BlockedNames / AllowedNames              ← 对所有消费者生效
L3 MCP Server      端口/自动启动默认值、bind 地址、Origin、Instructions      ← 进 VCS，但个人可覆盖
L4 客户端策略      managed-settings: 只允许 localhost MCP、禁用 bypass、强制 hook
L5 调用闸门+审计   PreToolUse gate（解析 call_tool）、PostToolUse 审计 JSONL
L6 VCS 与评审      agent 不保存不提交；人审 diff；CI 回归
```

越靠上越可靠（不依赖客户端配合）；越靠下越灵活（可以按人、按会话调整）。**L1/L2 是真正的安全边界，L4/L5 是治理和体验层。** 原因：MCP 没有认证，绕开 Claude Code 直接 POST 到 localhost 就能跳过 L4/L5。

### L1 引擎插件（项目仓库）

模板：`examples/claude-code/ue-project-snippets/uproject-plugins.fragment.json`。
- 先关 `AllToolsets`，再逐个启用需要的 toolset。不需要 shell、文件、MCP 客户端能力的项目，直接不启用这些插件。
- **L1 不完整**：①插件之间会互相拉入（`MediaToolset` → `FileSystemToolset`，`AnimationAssistantToolset` → `EditorToolset`）；②引擎模块本身就注册了危险工具，关插件去不掉：`Engine.ConsoleSubsystem.RunConsoleCommand`（可以执行 `py`，等于任意代码）、`SourceControl.SourceControlHelpers.SubmitChangelist/Revert/...`（可以直接提交到 Perforce）。详见 04 章第 5 节。**因此 L2 必须配。**
- 完全不想要 MCP 的项目或分支：`{"Name":"ModelContextProtocol","Enabled":false}`。注意 `AIAssistant` 依赖它（`AIAssistant.uplugin`），要一起评估。

### L2 ToolsetRegistry 名单（项目仓库，**推荐的主控制点**）

模板：`examples/claude-code/ue-project-snippets/DefaultGame.ini`。设置类见 `Engine/Plugins/Experimental/ToolsetRegistry/Source/ToolsetRegistry/Public/ToolsetRegistry/ToolsetRegistrySettings.h:12-59`，匹配逻辑见 `.../Private/ToolsetRegistry/Toolset.cpp:47-82`。
- **首选 `AllowedNames`（白名单模式，非空即生效）**：新引擎版本带来的新 toolset、新工具默认不可见，评审后再加。
- `BlockedNames` 作为兜底（**Block 优先于 Allow**），至少包括：`python_scripting.PythonScriptingTools`、`ConsoleSubsystem.RunConsoleCommand`、`SourceControlHelpers.(Submit|Revert|Delete|PushBranch|MergeBranch|Sync|CheckOut|SwitchBranch)`、`ShellToolset`、`FileSystemToolset`、`MCPClientToolset`。
- 匹配规则：每条规则**分别**和 toolset 名、每个工具全名（`<toolset>.<tool>`）比较；普通字符串是不区分大小写的子串匹配，`/.../` 是正则。工具全名以 toolset 名开头，所以一条子串规则能同时命中 toolset 和它的工具。**白名单的正则不要锚定到 toolset 全名**（例如 `/^X\.Y$/`），否则工具全名匹配不上，整个 toolset 会被禁掉。
- `AgentSkillBlocked/AllowedNames`：控制哪些 SKILL.md 可见。
- `SetObjectPropertiesBlockedClasses/Properties`：给通用属性写入工具划禁区。
- 被隐藏的工具返回的错误和“工具不存在”一样（`FunctionLibraryToolset.cpp:430-436`），agent 无法探测它是否存在。
- 只在编辑器启动时读一次，改完要重启。

**角色化（进阶）**：`IToolsetPermissionProvider`（`Engine/Source/Runtime/ToolsetCore/Public/ToolsetCore/ToolsetPermissionProvider.h:21-37`）提供 `GetGrantedRoles()` / `IsRestricted()`；toolset 通过 `IsToolsetHidden` / `GetToolsToHide` 响应（约 60 处已有实现）。5.9 树里**没有生产实现**，团队可以写一个编辑器插件，按登录用户或分支返回角色，例如 `Content`、`TechArt`、`Tools`，实现“同一个项目、不同人看到不同工具”。

### L3 MCP Server 设置

- `Config/DefaultEditorPerProjectUserSettings.ini`：下发默认值（模板在 `ue-project-snippets/`，引擎先例是 `Engine/Source/Programs/UnrealCanvasApp/Config/DefaultEditorPerProjectUserSettings.ini`）。建议：`bAutoStartServer=False`、团队端口段、`AdditionalAllowedOrigins` 留空。
- **禁止**在任何 Engine ini 里把 `[HTTPServer.Listeners] DefaultBindAddress` 改成 `any`。可以在 CI 里 grep 项目 Config，发现就报错。
- **Instructions**：`[/Script/ModelContextProtocol.ModelContextProtocolProjectSettings] Instructions=` 写在 `DefaultGame.ini`，每个客户端握手时都会收到。内容保持简短，详细规范放到项目 Skill。
- **项目 Skills**：`<Project>/Skills/<name>/SKILL.md` 由编辑器通过 AgentSkillToolset 分发（`Engine/Extras/AgentTools/Skills/README.md`）。好处是规范跟着项目分支走，不依赖每个人的客户端配置。示例：`examples/McpLab/Skills/mcplab-conventions/SKILL.md`。
- Python 的 restrictive mode（`Engine.Python.IsPythonInRestrictiveMode`，`PythonScriptPlugin.cpp:165-166`）目前标注为 work in progress，**暂时不要依赖它**。
- Analytics：是否关闭（cvar `ModelContextProtocol.EnableAnalytics=0`）由法务或安全团队决定。一般可以在 `DefaultEngine.ini` 的 `[ConsoleVariables]` 中统一设置（UE 通用做法，**本树中未专门验证这个 cvar 能否这样设置**）。

### L4 Claude Code 组织策略（IT 下发）

模板：`examples/claude-code/managed/managed-settings.json` → `C:\Program Files\ClaudeCode\managed-settings.json`。
- `allowedMcpServers` 写 `serverUrl: http://127.0.0.1:*/mcp`，`localhost` 也写一份（两者是否等价文档没说）。**不写端口通配就只匹配默认端口 80**。
- `allowManagedMcpServersOnly: true`：用户不能自己扩大白名单。
- `permissions.disableBypassPermissionsMode: "disable"`。
- **stdio 服务器要另外写 `serverCommand`。** 名单里只有 `serverUrl` 条目时，stdio 服务器没有可匹配的条目，会被拦掉，包括 `unreal_mcp_proxy`（02 章第 5 步）和 `UnrealInsightsMCP`。需要的话加上精确的 argv，例如 `{"serverCommand": ["D:\\\\tools\\\\unreal_mcp_proxy.exe", "--mcp-json", "..."]}`。argv 必须逐项完全一致，所以 proxy 要安装到统一路径。
- 注意：`managedMcpServers` **不接受** `http://`（包括 localhost），所以不能用它下发 UE 服务器；要用项目 `.mcp.json`，或者 `managed-mcp.json`（后者是排他控制，会禁掉用户自己的所有 MCP 服务器）。
- 非交互运行（`claude -p`、Agent SDK）会**不经确认**直接加载 `.mcp.json`。CI 中用 `--strict-mcp-config --mcp-config <file>` 显式指定服务器。

### L5 调用闸门与审计（项目仓库）

模板：`examples/claude-code/.claude/`。
- **gate**（PreToolUse，matcher 写 `mcp__unreal-mcp__.*`，注意 hook matcher 是正则，只写 `mcp__unreal-mcp` 匹配不到任何东西）：解析 `call_tool` 的 `toolset_name` + `tool_name`，按 `ue-mcp-policy.json` 返回 allow/ask/deny。**必须配 `"onFailure": "block"`**，否则 hook 崩溃时会放行。
- **policy 回归测试**：`scripts/Test-McpPolicy.ps1` + `ue-mcp-policy.cases.json`，用 `list_toolsets` / `describe_toolsets` 拿到的**真实工具名**做用例。实测教训：C++ toolset 名是 `<Module>.<Class>`，按“toolset 名就是模块名”去写锚定正则，规则会悄无声息地失效（2026-12-13 第 1 课实测）。
- **audit**（PostToolUse）：每次调用写一行 JSONL（用户、会话、工具、参数、耗时、截断后的结果）。团队级审计就把这个文件接进日志平台（Splunk/ELK 等）。
- UE 侧可以作为补充：编辑器日志 `LogModelContextProtocol`、`ModelContextProtocol.DumpState`。UE 侧**没有**专门的审计日志（grep `audit` 无结果）。
- 可追溯：约定 agent 创建的对象一律打 `agent` 标签（McpLab 示例），评审时一次查出来。

### L6 VCS 与评审

- agent **不保存 package、不提交、不 checkout**（写进 Instructions 和 Skill；能力层面不给 save/submit 类工具，或者把它们放进 gate 的 ask/deny）。
- 人保存、人提交。Blueprint 用编辑器的 Diff 工具评审（EditorToolset 的 `BlueprintDiffTools` 可以读 Perforce 版本）。
- 无头批处理场景参考 `UnrealConsoleRuntime`：修改类工具在没有 `-p4` 和可用 Perforce 时直接拒绝执行（`UCAssetToolset.cpp:242-252`）。这个“没有 VCS 就不准写”的做法值得借鉴。

## 2. 角色分级（示例）

| 级别 | 人群 | 可见工具（L1+L2+权限 provider） | 客户端闸门（L5） |
|---|---|---|---|
| R0 只读 | 所有人、新人、外包 | READ 类 toolset | 全部 allow |
| R1 内容编辑 | 关卡、策划、美术 | + WRITE 类（关卡、资产、Blueprint、Tags） | WRITE 走 ask |
| R2 工具开发 | TA、工具程序 | + 项目自定义 toolset 的开发版本 | WRITE allow，EXECUTE ask |
| R3 Execute | 极少数人，在隔离的机器或分支上 | + `execute_python` 等 | 全部 ask + 审计复核 |
| CI | 构建机 | 精确白名单（自动生成） | `--strict-mcp-config` + deny 兜底 |

## 3. 自定义 Toolset 的研发流程

1. **归属**：每个 toolset 有 owner，放在项目 `Plugins/<Team>Toolset/`，和游戏代码分开。
2. **命名**：`<Team><Domain>Tools`（Python 模块名为 `<team>_<domain>_toolset`），避免和引擎 toolset 撞名。
3. **评审清单**：03 章最后一节（mode、粒度、Undo、有界、校验、可追踪、描述、测试）。
4. **测试**：Python 用 `unittest` 加 `register_test_runner('<pkg>.tests', 'Project.Toolsets.<Name>')`，C++ 用 Automation Spec。
5. **发布**：toolset 改动同时更新 L2 白名单、L5 policy；在 PR 描述里写清新工具的 accessMode。
6. **弃用**：保留旧名一个版本，docstring 里写 “Deprecated: use X”。

## 4. CI 门禁（建议）

| 门禁 | 做法 |
|---|---|
| 服务器冒烟 | `UnrealEditor-Cmd.exe <proj> -AgentMode -ModelContextProtocolStartServer -ModelContextProtocolPort=<free> ...` + `python -I Engine/Extras/AgentTools/mcp/mcp_smoke.py live --port <p> --expect-tool list_toolsets` |
| 工具清单基线 | 导出 `describe_toolsets(include_schemas=true)`，与仓库里的基线 diff：**新增工具、accessMode 变化、schema 变化都必须在 PR 中评审** |
| 自动生成策略 | 用上面的 schema 中的 `annotations.accessMode` 生成 `AllowedNames` 和 `ue-mcp-policy.json` 的 allow 名单（READ 才自动放行） |
| 引擎回归 | 升级引擎后跑 `Automation RunTests AIAssistant.ModelContextProtocol`、`AIAssistant.ToolsetRegistry`、项目 toolset 测试。注意固定端口：一台机器同时只跑一棵引擎树 |
| 配置检查 | grep 项目 Config：禁止 `DefaultBindAddress=any`、非空的 `AdditionalAllowedOrigins`、`BlockedNames` 被删 |

## 5. 推广节奏

1. **第 1–2 周（试点 3–5 人）**：R0 只读 + 审计。收集“想让 agent 做的事”。
2. **第 3–4 周**：开放 R1，引入 gate 和 Instructions/Skill；每周复盘审计日志里的 deny 和 ask 记录。
3. **第 5 周起**：自定义 toolset 走第 3 节的流程；CI 基线上线；IT 下发 managed-settings。
4. **每次引擎升级**：先在分支上跑 CI 门禁，比对工具清单，再合入。

## 6. 法务与合规提示

- EULA 6(e)：通过 MCP 发给 LLM 的数据属于 Licensed Technology，需要确保 LLM 提供方不拿它训练。选型和合同里要写清楚。
- 插件是 `NoRedist`：不要把依赖 MCP 的功能打包发给玩家。
- 团队内共享引擎代码或片段，以 EULA 第 3、4 节为准。
