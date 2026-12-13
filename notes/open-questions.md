# 待验证清单（引擎编译完成后逐条勾掉）

2026-12-13 第一次实测：编辑器在 01:56 启动，首次编译着色器后，MCP 在 02:14 起来。原始输出在 `logs/`（gitignore，不提交）。

- [x] 编辑器默认是否自动启动 MCP：本次用了 `-ModelContextProtocolStartServer`，**未单独验证** Base ini 的自动启动 → 仍待验证（不带这个参数启动一次）
- [x] `list_toolsets` 实际清单：**142 个 toolset**（McpLab 带 BlockedNames 的情况下）。CommonUIToolset **在列**（`UE59-DISABLED.md` 的说法有误）
- [x] **默认启用链属实**：McpLab 只启用了 4 个插件，日志却挂载了 AllToolsets、EditorToolset、ShellToolset、FileSystemToolset、MCPClientToolset、MediaToolset、AIAssistant
- [x] McpLab toolset 加载成功，名字 = `mcplab_toolset.toolsets.level_tools.McpLabLevelTools`（和预测一致）
- [x] 输出 schema：返回值包在 `{"returnValue": ...}` 里；`list[McpLabClassCount]` → 对象数组；`unreal.Vector` → `{x,y,z}`；docstring 的 Args 变成字段 description；`accessMode: read|write` + `readOnlyHint`
- [x] `count_actors_by_class` 调用成功（默认关卡是开放世界：64 个 LandscapeStreamingProxy、64 个 WorldPartitionHLOD……）
- [ ] `spawn_point_light` 能否 Undo（需要在编辑器里手动按 Ctrl+Z 确认）
- [ ] `-ini:...:bEnableToolSearch=False` 能否在单次运行中关闭 Tool Search
- [x] `BlockedNames` 生效：`python_scripting`、ShellToolset、FileSystemToolset、MCPClientToolset 整个从清单中消失；`Engine.ConsoleSubsystem` 只剩 Get/Search/SetCVar，`RunConsoleCommand` 被隐藏；`SourceControlHelpers` 的 Submit*/Revert*/Delete*/PushBranch/MergeBranch 被隐藏
- [x] 决定（2026-12-13）：`Sync`、`CheckOut`、`SwitchBranch` 也加入拦截（三处：McpLab、团队 ini 片段、Claude Code policy）
- [x] 重启后确认：Sync / CheckOut / SwitchBranch / SubmitChangelist 已隐藏；`GetCheckedOutAssets`、`QueryHistory` 仍可见（该 toolset 剩 31 个工具）
- [ ] 仍可见、待评估：`RestoreAsLatest`、`Resolve*`、`MoveFilesToChangelist`、`CreateBranch`、`RestoreBranch`
- [x] 项目 Skill 通过 MCP 分发：`ToolsetRegistry.AgentSkillToolset.ListSkills` 返回 `/Skills/Project/mcplab-conventions`（共 34 个 skill 路径）
- [x] 冒烟测试：`unreal-mcp 5.9.0-0`，协商出的协议是 2025-11-25，capabilities = resources + tools，4 个元工具
- [ ] Claude Code：工具名形式 `mcp__unreal-mcp__call_tool`；hook 在 Windows 下的执行 shell；`$CLAUDE_PROJECT_DIR` 展开
- [ ] Claude Code：`allowedMcpServers` 的 `http://127.0.0.1:*/mcp` 能否匹配
- [ ] proxy `install --mcp-json` 的行为

## 实测中发现的其他事情

- 编辑器首次启动时往 `examples/McpLab/Config/DefaultEngine.ini` 写入了 `AndroidFileServerRuntimeSettings`，**包括一个 `SecurityToken`**。不要把它提交到共享仓库；团队项目里要在评审 `Config/` 改动时注意这类自动写入。
- 首次启动的着色器编译约 18 分钟（16 逻辑核）；第二次启动约 2 分钟。
- 关闭编辑器时卡在退出流程（日志停在 `LogNFORDenoise ... shutting down`，CPU 为 0，等了 3 分钟以上），只能强制结束。退出前有一个往 datarouter.ol.epicgames.com 的分析请求没完成，可能有关，未确认。
