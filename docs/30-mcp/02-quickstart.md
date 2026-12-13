# 02 Quickstart：Claude Code ↔ UE 5.9 编辑器

> 状态：**待在本机验证**（写作时引擎还在编译）。验证完请在 `notes/mcp-quickstart-log.md` 记录实际输出，并修正本文。

## 0. 前提

- 编辑器已编译：`D:\workspace\UnrealEngine\Engine\Binaries\Win64\UnrealEditor.exe`
- 已安装 Claude Code，Python 3 在 PATH 中（冒烟测试用）
- 示例项目：`D:\workspace\ue59-learning\examples\McpLab`（不需要编译 C++）

## 1. 关联引擎并启动编辑器

```powershell
cd D:\workspace\ue59-learning
.\scripts\Set-EngineAssociation.ps1 -Project .\examples\McpLab\McpLab.uproject
.\scripts\Start-McpEditor.ps1 -Project .\examples\McpLab\McpLab.uproject -Port 8111
```

`Start-McpEditor.ps1` 实际执行的是：

```bat
UnrealEditor.exe <McpLab.uproject> -ModelContextProtocolStartServer -ModelContextProtocolPort=8111
```

- 按 `Engine/Config/BaseEditorPerProjectUserSettings.ini:1024-1025`，编辑器本来就会自动启动 MCP；显式加 `-ModelContextProtocolStartServer` 是为了不受个人设置影响。
- **每个编辑器实例用不同的端口**。默认的 8000 很容易冲突；端口绑定失败时日志里会提示用 `-ModelContextProtocolPort`。
- 启动日志里会出现一条 EULA 警告（`ModelContextProtocolServer.cpp:700`）：通过本插件发给 LLM 服务的数据属于 EULA 定义的 *Licensed Technology*，你需要确保 LLM 提供方不会拿它做训练（EULA 6(e)）。**团队选 LLM 供应商时必须核对这一条。**

## 2. 冒烟测试（不经过 Claude，先确认服务器正常）

```powershell
.\scripts\Test-Mcp.ps1 -Port 8111
```

它调用引擎自带的 `Engine\Extras\AgentTools\mcp\mcp_smoke.py`（`wait` + `live`），依次执行 initialize → tools/list → 删除 session。
在 Tool Search 开启（默认）的情况下，应当看到 4 个元工具：`list_toolsets / describe_toolsets / describe_tools / call_tool`。

**2026-12-13 实测结果**：`PASS | server unreal-mcp 5.9.0-0 | protocol 2025-11-25 | 4 tools`。首次启动时要先编译着色器，约 18 分钟后 MCP 才起来。

`mcp_smoke.py` 会截断工具返回的内容。要看完整结果，用本仓库的 `scripts/mcp_call.py`（只用标准库）：

```powershell
python -I scripts\mcp_call.py --port 8111 list_toolsets
python -I scripts\mcp_call.py --port 8111 call_tool '{"toolset_name":"mcplab_toolset.toolsets.level_tools.McpLabLevelTools","tool_name":"count_actors_by_class","arguments":{}}'
```

## 3. 在 Claude Code 中注册服务器，并装上闸门

**推荐**：把团队模板复制进项目，不要用编辑器里的 “Generate Client Config”。

```powershell
cd D:\workspace\ue59-learning
Copy-Item examples\claude-code\.mcp.json examples\McpLab\
Copy-Item -Recurse examples\claude-code\.claude examples\McpLab\
```

复制进去的 `.mcp.json` 和 `.claude/` 已经加进本仓库的 `.gitignore`，以 `examples/claude-code/` 下的模板为准。
`.mcp.json` 默认指向 `http://127.0.0.1:8111/mcp`，可以用环境变量 `UE_MCP_URL` 覆盖。

> ⚠️ **不要对 `call_tool` 选择 “always allow”。** UE 默认开启 Tool Search，所有 toolset 工具都通过同一个 `call_tool` 调用，一次 “always allow” 就等于放行了全部工具。区分工具要靠 `.claude/hooks/ue-mcp-gate.ps1`（05 章 L5）。
> McpLab 已经在 `Config/DefaultGame.ini` 里用 `BlockedNames` 隐藏了代码执行、Shell、文件系统、版本控制提交这几类工具（05 章 L2）。要采集“出厂默认”的工具清单作为基线，请另外建一个干净的模板项目。

也可以不复制模板，直接执行 `claude mcp add --transport http unreal-mcp http://127.0.0.1:8111/mcp --scope project`。这条命令写出的 `.mcp.json` 位置未经验证，第 5 步的 proxy 依赖这个文件的路径，所以优先用复制的方式。

**为什么不用 Generate Client Config？** 源码版引擎会把 `.mcp.json` 写到**引擎根目录** `D:\workspace\UnrealEngine\`（`ModelContextProtocolClientConfig.cpp:229-234`：非 Installed 引擎用 `FPaths::RootDir()`）。而 UE 仓库的 `.gitignore:81` 有 `!*.json`，这个文件会作为未跟踪文件出现在引擎仓库里，污染它。Launcher 安装版引擎才会写到项目目录。

## 4. 第一次对话

在 `examples/McpLab` 目录启动 `claude`，先运行 `/mcp` 确认 `unreal-mcp` 已连接，然后依次试：

1. “列出 Unreal 编辑器里可用的 toolset。”（→ `list_toolsets`）
2. “McpLab toolset 有哪些工具？”（→ `describe_toolsets`）
3. “用 McpLab 统计当前关卡里各类 Actor 的数量。”（→ `call_tool`，只读）
4. “用 McpLab 在原点生成一个 PointLight，标签设为 agent。”（写操作。生成后在编辑器里按 Ctrl+Z，验证能撤销）

## 5. 可选：stdio proxy（编辑器重启时连接不断）

```powershell
cd D:\workspace\UnrealEngine\Engine\Plugins\Experimental\ModelContextProtocol\Extras\Proxy
.\Bin\Win64\unreal_mcp_proxy.exe --mcp-json D:\workspace\ue59-learning\examples\McpLab\.mcp.json install
```

- `install` 要求 `.mcp.json` 已经有一个 `unreal-mcp` 的 http 条目。它把这个条目替换成 `unreal-mcp-proxy`（stdio 方式），原条目备份在 `_upstreamEntry`；`uninstall` 用来恢复（`Extras/Proxy/README.md`、`cmd/unreal_mcp_proxy/install.go`）。
- **一定要带 `--mcp-json`**。不带的话，proxy 从自身所在目录向上查找 `.mcp.json`，找到的会是引擎根目录。
- 写进 `.mcp.json` 的 proxy 路径是**本机绝对路径**，不适合提交到团队仓库（05 章讨论替代方案）。

## 6. 排错

| 现象 | 检查 |
|---|---|
| 连不上 | 编辑器日志搜 `LogModelContextProtocol`；在控制台执行 `ModelContextProtocol.DumpState` |
| 端口被占用 | 换 `-ModelContextProtocolPort`；用 `netstat -ano \| findstr 8111` 查占用进程 |
| 新写的 toolset 不出现 | 控制台执行 `ModelContextProtocol.RefreshTools`，然后在 Claude Code 里重连（`/mcp`） |
| 调用报 modal dialog / slow task | 编辑器里有弹窗或进度条没关，先处理掉 |
| 403 | 请求带了非本机 Origin（通常是浏览器类客户端） |
