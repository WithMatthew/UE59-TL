# McpLab

最小的 UE 5.9 项目，用来演示下面这些内容。从第 2 课开始带一个 C++ 游戏模块 `Source/McpLab`（`AMcpLabGameMode`、`AMcpLabPawn`），默认 GameMode 是依赖这个模块的 `Content/McpLab/BP_McpLabGameMode`。

> **新 checkout 先编译**：`Engine\Build\BatchFiles\Build.bat McpLabEditor Win64 Development -Project="<路径>\McpLab.uproject"`，或者先用 `GenerateProjectFiles.bat -project=... -game -engine` 生成 `McpLab.sln`，再在 VS 里编译 Development Editor。不先编译的话，编辑器会提示模块缺失。



| 文件 | 演示点 |
|---|---|
| `McpLab.uproject` | 显式启用 PythonScriptPlugin / ToolsetRegistry / ModelContextProtocol / 自定义插件 |
| `Plugins/McpLabToolset/` | **纯 Python 的 Toolset 插件**（没有 Source/，不需要编译） |
| `.../mcplab_toolset/toolsets/level_tools.py` | 2 个 READ 工具 + 1 个 WRITE 工具；`ScopedEditorTransaction` 用于撤销；输出 UStruct 列表 |
| `Config/DefaultEditorPerProjectUserSettings.ini` | 团队下发的 MCP 个人设置**默认值**（端口、自动启动、Tool Search） |
| `Config/DefaultGame.ini` | 项目级 MCP Instructions（进 VCS，发给所有客户端），以及 ToolsetRegistry `BlockedNames` 兜底（隐藏代码执行、Shell、文件系统、版本控制提交类工具） |
| `Skills/mcplab-conventions/SKILL.md` | 由编辑器通过 MCP 分发的项目 Skill |
| `Source/McpLab/` | 第 2 课：反射宏 → Details/BP/MCP schema；`BlueprintImplementableEvent` |
| `Content/McpLab/BP_McpLab*.uasset` | 第 2 课：由 agent 通过 MCP 创建的 BP 子类（见 `notes/week2.md`） |

运行步骤：[docs/30-mcp/02-quickstart.md](../../docs/30-mcp/02-quickstart.md)。

**状态：未在本机运行验证。** 预期可能需要调整的地方：
- `EngineAssociation` 为空 → 先运行 `scripts/Set-EngineAssociation.ps1`
- 返回 `list[UStruct]` 时生成的 schema，以实际运行结果为准
- 工具全名：按 `FunctionLibraryToolset.cpp:498-537` 的规则，Python toolset 名 = `<Python 模块点路径>.<类名>`，预期为
  `mcplab_toolset.toolsets.level_tools.McpLabLevelTools`，工具名再加上 `.count_actors_by_class`
- 如果 toolset 没出现：看 Output Log 里 `LogPython` 和 ToolsetRegistry 的报错，然后执行 `ModelContextProtocol.RefreshTools`
