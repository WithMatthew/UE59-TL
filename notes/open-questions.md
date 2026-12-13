# 待验证清单（引擎编译完成后逐条勾掉）

- [ ] 编辑器默认是否自动启动 MCP（Base ini `bAutoStartServer=True`）
- [ ] `list_toolsets` 实际清单；EditorToolset / ShellToolset / FileSystemToolset / CommonUIToolset 是否在列
- [ ] McpLab：toolset 能否加载；真实名字是不是 `mcplab_toolset.toolsets.level_tools.McpLabLevelTools`
- [ ] McpLab：`list[McpLabClassCount]` 的输出 schema；`spawn_point_light` 能否 Undo
- [ ] `-ini:EditorPerProjectUserSettings:[...]:bEnableToolSearch=False` 能否在单次运行中关闭 Tool Search
- [ ] `DefaultGame.ini` 的 `BlockedNames` 是否同时作用于 toolset 名和工具全名；被拦的工具在 `list_toolsets` 中是否消失
- [ ] Claude Code：工具名形式 `mcp__unreal-mcp__call_tool`；hook 在 Windows 下的执行 shell；`$CLAUDE_PROJECT_DIR` 展开
- [ ] Claude Code：`allowedMcpServers` 的 `http://127.0.0.1:*/mcp` 能否匹配
- [ ] proxy `install --mcp-json` 的行为
- [ ] `Engine.ConsoleSubsystem` 和 `SourceControl.SourceControlHelpers` 在编辑器中是否可见、真实名字；McpLab 的 `BlockedNames` 能否把它们隐藏
- [ ] McpLab 的 Output Log 是否出现 `McpLab: registered McpLabLevelTools`
