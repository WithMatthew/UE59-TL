# 待验证清单（引擎编译完成后逐条勾掉）

2026-12-13 第一次实测：编辑器在 01:56 启动，首次编译着色器后，MCP 在 02:14 起来。原始输出在 `logs/`（gitignore，不提交）。

- [x] 编辑器默认是否自动启动 MCP：本次用了 `-ModelContextProtocolStartServer`，**未单独验证** Base ini 的自动启动 → 仍待验证（不带这个参数启动一次）
- [x] `list_toolsets` 实际清单：**118 个 toolset**（最初数成 142，是把描述里以 `- ` 开头的说明行也算进去了）（McpLab 带 BlockedNames 的情况下）。CommonUIToolset **在列**（`UE59-DISABLED.md` 的说法有误）
- [x] **默认启用链属实**：McpLab 只启用了 4 个插件，日志却挂载了 AllToolsets、EditorToolset、ShellToolset、FileSystemToolset、MCPClientToolset、MediaToolset、AIAssistant
- [x] McpLab toolset 加载成功，名字 = `mcplab_toolset.toolsets.level_tools.McpLabLevelTools`（和预测一致）
- [x] 输出 schema：返回值包在 `{"returnValue": ...}` 里；`list[McpLabClassCount]` → 对象数组；`unreal.Vector` → `{x,y,z}`；docstring 的 Args 变成字段 description；`accessMode: read|write` + `readOnlyHint`
- [x] `count_actors_by_class` 调用成功（默认关卡是开放世界：64 个 LandscapeStreamingProxy、64 个 WorldPartitionHLOD……）
- [x] `spawn_point_light` 能 Undo：经 Claude Code 调用后，在编辑器里按 Ctrl+Z，灯消失了
- [ ] `-ini:...:bEnableToolSearch=False` 能否在单次运行中关闭 Tool Search
- [x] `BlockedNames` 生效：`python_scripting`、ShellToolset、FileSystemToolset、MCPClientToolset 整个从清单中消失；`Engine.ConsoleSubsystem` 只剩 Get/Search/SetCVar，`RunConsoleCommand` 被隐藏；`SourceControlHelpers` 的 Submit*/Revert*/Delete*/PushBranch/MergeBranch 被隐藏
- [x] 决定（2026-12-13）：`Sync`、`CheckOut`、`SwitchBranch` 也加入拦截（三处：McpLab、团队 ini 片段、Claude Code policy）
- [x] 重启后确认：Sync / CheckOut / SwitchBranch / SubmitChangelist 已隐藏；`GetCheckedOutAssets`、`QueryHistory` 仍可见（该 toolset 剩 31 个工具）
- [ ] 仍可见、待评估：`RestoreAsLatest`、`Resolve*`、`MoveFilesToChangelist`、`CreateBranch`、`RestoreBranch`
- [x] 项目 Skill 通过 MCP 分发：`ToolsetRegistry.AgentSkillToolset.ListSkills` 返回 `/Skills/Project/mcplab-conventions`（共 34 个 skill 路径）
- [x] 冒烟测试：`unreal-mcp 5.9.0-0`，协商出的协议是 2025-11-25，capabilities = resources + tools，4 个元工具
- [x] Claude Code：工具名是 `mcp__unreal-mcp__call_tool`（连字符保留）；PreToolUse 和 PostToolUse hook 在 Windows 下都正常执行（`$CLAUDE_PROJECT_DIR` 能展开，审计日志记下了全部 8 次调用）
- [x] 写操作（spawn）按 policy 弹窗询问
- [x] **发现 policy bug**：`^LiveCodingToolset\.CompileLiveCoding$` 没匹配上，因为 C++ toolset 名是 `<Module>.<Class>`（`LiveCodingToolset.LiveCodingToolset`）；`^PluginToolset\..*(Enable|Create)` 误伤了 `IsEnabled` 和 `ListEnabledPlugins`。已修复，并新增 `scripts/Test-McpPolicy.ps1`（25 个用例，全部用真实工具名）
- [x] Claude Code 会把耗时的 MCP 调用放到后台执行（第一次调用 `list_toolsets` 就被放到后台）
- [ ] Claude Code：`allowedMcpServers` 的 `http://127.0.0.1:*/mcp` 能否匹配
- [ ] proxy `install --mcp-json` 的行为

- [ ] （第 2 课，机制是推断，待复现）`ObjectToolset.SetProperties` 改 BP 的 CDO 后，没有调用 `MarkBlueprintAsModified`，清单 `CustomPropertyListForPostConstruction` 没有刷新，结果 PIE 实例拿不到新值，直到重新编译或重启编辑器。详见 `notes/week2.md`。是否向上游反馈？
- [ ] （第 2 课）审计 hook 应该同时记录 PreToolUse 的决定；PostToolUse 的 response 是 task 占位内容，确认 UE 的 MCP tasks 能力和 Claude Code 是怎么交互的
- [ ] （第 2 课）gate 改为按 `accessMode` 判断读写，不再靠工具名正则（`GetOrCreateDirectorBlueprint` 漏洞已用临时补丁修复）
- [ ] （第 2 课）`0.0.0.0:1985`（Trace 控制端口）的运行时行为，以及团队环境要不要用 `-tracehost` 或防火墙限制它

- [ ] （第 2 课）`Show-McpDecisions.ps1` 的 not-run 分类（人点了拒绝，所以没有 PostToolUse 记录）未实测

## 实测中发现的其他事情

- 编辑器首次启动时往 `examples/McpLab/Config/DefaultEngine.ini` 写入了 `AndroidFileServerRuntimeSettings`，**包括一个 `SecurityToken`**。不要把它提交到共享仓库；团队项目里要在评审 `Config/` 改动时注意这类自动写入。
- 首次启动的着色器编译约 18 分钟（16 逻辑核）；第二次启动约 2 分钟。
- 关闭编辑器时卡在退出流程（日志停在 `LogNFORDenoise ... shutting down`，CPU 为 0，等了 3 分钟以上），只能强制结束。退出前有一个往 datarouter.ol.epicgames.com 的分析请求没完成，可能有关，未确认。
