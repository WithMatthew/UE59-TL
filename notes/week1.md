# Week 1 笔记

## 第 1 课（2026-12-13）

### Part 1：编辑器速览
- 当前关卡 `/Temp/Untitled_1`：未保存的临时包。UE 用包路径（`/Game/...`、`/<Plugin>/...`、`/Temp/...`），不是文件路径。
- 默认关卡是 World Partition 开放世界：Landscape 切成 64 个 `LandscapeStreamingProxy`，64 个 `WorldPartitionHLOD`，还有 `WorldDataLayers`；每个 Actor 单独存一个文件（OFPA）。
- `stat unit`：Game ≈ 3.0 ms，Draw ≈ 1.95 ms，GPU ≈ 2.6 ms。三者**流水线并行**，帧时间约等于最大值，不是相加 → 瓶颈在 Game Thread。
  - `GGameThreadTime` = 线程总时间 − 等待时间（`Engine/Source/Runtime/Engine/Private/UnrealClient.cpp:1845`）
  - 显示值做了指数平滑 0.9/0.1（`UnrealClient.cpp:386-394`）
- PIE 能飞：没有设置 GameMode → `GlobalDefaultGameMode=/Script/Engine.GameModeBase`（`Engine/Config/BaseEngine.ini:17`）→ `DefaultPawnClass = ADefaultPawn`（`GameModeBase.cpp:72`），这个 Pawn 自带飞行移动组件。

### Part 2：调试器
实测调用栈（编辑器模式）：
```
WinMain → LaunchWindowsStartup → GuardedMainWrapper → GuardedMain (Launch.cpp:208, EngineTick 循环)
  → FEngineLoop::Tick (LaunchEngineLoop.cpp:5731)
    → [LaunchEngineLoop.cpp:6013] GEngine->Tick
      → UUnrealEdEngine::Tick (:547) → UEditorEngine::Tick (EditorEngine.cpp:1815)
        → [EditorEngine.cpp:2035] UWorld::Tick (LevelTick.cpp:1508)
```
- 游戏进程走的是 `UGameEngine::Tick`，编辑器走 `UUnrealEdEngine` → `UEditorEngine`；两者在 `UWorld::Tick` 汇合。
- 线程：进程里共 148 个线程，约 65 个属于 UE：GameThread、RenderThread 0、RHIThread、Background Worker #1–11（TaskGraph / UE::Tasks 工作线程）、IOThreadPool #0–3 ……

### 小实验：调试器停住时调用 MCP
- 现象：Game Thread 停在断点时，`mcp_call.py` 卡住不返回；连续按几次 F5 让它走几帧，才会输出结果。
- 原因：
  1. HTTP 服务器每帧在 Game Thread 上被 tick 一次（`HTTPServer/Private/HttpServerModule.cpp:237` → `HttpListener.cpp:155`：`AcceptConnections` → `TickConnections`），MCP 的路由和 `tools/call` 都在 Game Thread 上执行。
  2. `mcp_call.py` 依次发 4 个 HTTP 请求：initialize → notifications/initialized → tools/call → DELETE。每个请求至少要等一帧才被处理，再加上建立连接 → 大约 5 帧。
- 推论（对应 `docs/30-mcp/01-architecture.md` 第 6 节和 04 章）：
  - **MCP 的延迟和吞吐受编辑器帧率限制**。编辑器卡顿、被调试器暂停、有模态框弹出时，MCP 也跟着停。
  - 编辑器在后台时会降频（Use Less CPU when in Background）。工具**执行期间**，ToolsetRegistry 会临时取消这个降频（`ToolsetRegistry.cpp:70-80`），但在调用之间的握手阶段，降频仍然生效（推断）。
  - 一个慢工具会直接让编辑器掉帧，所以工具要短、要异步。

### Part 3：Claude Code 驱动编辑器
- 发现类元工具：自动批准；`count_actors_by_class`：policy 放行；`spawn_point_light`：弹窗询问，批准后在编辑器里按 Ctrl+Z 能撤销。
- 审计日志 `%LOCALAPPDATA%\ue-mcp-audit\audit.jsonl` 记下了全部调用（工具全名、耗时 100–255 ms）。**更正（第 2 课）**：这个耗时不是工具执行时间，见 `week2.md` 的"治理发现"。
- **教训**：deny 规则 `^LiveCodingToolset\.CompileLiveCoding$` 没生效，因为 C++ toolset 名是 `<Module>.<Class>` → 工具全名是 `LiveCodingToolset.LiveCodingToolset.CompileLiveCoding`。调用落到 ask 规则，只要人点了允许就会执行。
  - 名字启发式的策略很容易写错：**policy 必须用真实工具名做回归测试**（`scripts/Test-McpPolicy.ps1`）。
  - 也印证了 05 章的结论：真正的边界在引擎侧的 `BlockedNames`，客户端闸门只是治理层。
- 计数陷阱：`list_toolsets` 实际是 118 个 toolset，我最初数成 142（把描述里以 `- ` 开头的说明行也算进去了）。

### 我的疑问
- （待记录）
