# Claude Code × UE MCP 团队配置模板

> 状态：**模板，未在本机验证**。Claude Code 的行为以官方文档为准（code.claude.com/docs：mcp、managed-mcp、permissions、hooks、settings），本模板写作时间为 2026-12。

| 文件 | 放到哪里 | 作用 |
|---|---|---|
| `.mcp.json` | UE 项目仓库根目录（进 VCS） | 注册 `unreal-mcp`；端口通过 `UE_MCP_URL` 环境变量按人覆盖 |
| `.claude/settings.json` | 项目仓库（进 VCS） | 自动批准 3 个发现类元工具；PreToolUse 走 gate hook；PostToolUse 写审计日志 |
| `.claude/hooks/ue-mcp-gate.ps1` + `ue-mcp-policy.json` | 项目仓库 | 解析 `call_tool` 的 `toolset_name/tool_name`，按策略返回 allow / ask / deny |
| `.claude/hooks/ue-mcp-audit.ps1` | 项目仓库 | 写 JSONL 到 `%LOCALAPPDATA%\ue-mcp-audit\audit.jsonl` |
| `managed/managed-settings.json` | IT 下发到 `C:\Program Files\ClaudeCode\` | 组织级：只允许 localhost 上的 MCP、禁用 bypass 模式、强制 gate hook |
| `ue-project-snippets/*` | 合并进 UE 项目的 `Config/` 和 `.uproject` | 引擎侧的第一道防线（见 05 章） |

## 需要验证的点

1. Windows 上 hook 命令默认在 Git Bash 下执行，`$CLAUDE_PROJECT_DIR` 能否正确展开、`powershell.exe` 能否找到。
2. MCP 工具名在 Claude Code 中的形式（是不是 `mcp__unreal-mcp__call_tool`，连字符是否保留）。
3. 关掉 Tool Search 后，带 `.` 的工具名（`EditorToolset.ActorToolset.X`）在 Claude Code 里会被转成什么样。
4. `allowedMcpServers` 的 `serverUrl` 通配符能否匹配 `http://127.0.0.1:8111/mcp`；只有 `serverUrl` 条目时 stdio 服务器（proxy、UnrealInsightsMCP）会被拦，需要另加 `serverCommand`。
5. `enabledMcpjsonServers` 的取值格式（这里假定是服务器名数组，文档未确认）。

验证方法：`claude --debug`，以及 `/mcp`、`/permissions`、`/hooks`。

## 设计说明

- **为什么不直接写权限规则？** UE 默认开启 Tool Search，所有 toolset 工具都通过同一个 `call_tool` 调用，规则无法区分 `execute_python` 和一个普通的 getter。
- **名字启发式不等于安全。** policy 里按 Get/List 前缀放行只是**便利**措施，真正的安全边界在引擎侧的 `BlockedNames` 和插件禁用。推荐的进阶做法：在 CI 中导出所有工具的 schema（`annotations.accessMode`），**自动生成**精确的 allow 名单，以 PR 形式评审（05 章第 6 节）。
- **hook 是 fail-open 的**，所以 gate 配了 `"onFailure": "block"`。审计 hook 故意不阻塞。
