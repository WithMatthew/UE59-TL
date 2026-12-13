# 20 Engine Dev 轨

目标：能在 UE 源码中定位任何子系统的入口，理解反射、主循环、渲染、构建的骨架，并能安全地改引擎和写引擎插件。

所有路径相对 `D:\workspace\UnrealEngine`，行号对应本机 5.9 分支，写作时已核对。

## 1. 源码地图（第 1 周）

```
Engine/Source/
  Runtime/    运行时模块（约 200 个）：Core, CoreUObject, Engine, Renderer, RHI, RenderCore, SlateCore ...
  Editor/     编辑器模块：UnrealEd, LevelEditor ...
  Developer/  开发期工具：TraceInsights, FunctionalTesting ...
  Programs/   独立程序：UnrealBuildTool, AutomationTool, Shared/EpicGames.UHT ...
  ThirdParty/
Engine/Plugins/  大量功能以插件形式存在（MCP、Toolsets 在 Plugins/Experimental）
Engine/Shaders/  HLSL/USF
```

练习：从 `UnrealEditor.Target.cs` 出发，找出编辑器链接了哪些模块。

## 2. 构建系统（第 1 周）

- **UBT**：`Engine/Source/Programs/UnrealBuildTool`。读一遍 `ModuleRules` 的常用字段（`PublicDependencyModuleNames`、`PCHUsage`）。
- **UHT**：`Engine/Source/Programs/Shared/EpicGames.UHT`（C#）。看一个 `*.generated.h`，理解 `GENERATED_BODY()` 展开后有什么。
- 增量技巧（出自 `Engine/Extras/AgentTools/ProjectTemplate/AGENTS.md`）：`-SingleFile=`、`-Module= -NoLink`、`-Mode=JsonExport`。
- Live Coding：改 `.cpp` 不重启编辑器。改头文件或反射结构时，仍然需要完整编译。

## 3. UObject 与反射（第 2 周）

- `Engine/Source/Runtime/CoreUObject/Public/UObject/Object.h`
- GC：`Engine/Source/Runtime/CoreUObject/Private/UObject/GarbageCollection.cpp:6422`（`CollectGarbage`）
- 需要搞懂的问题：
  1. `UPROPERTY` 如何让 GC 追踪引用？裸指针会怎样？（`TObjectPtr`、`TWeakObjectPtr`）
  2. CDO 是什么时候创建的？
  3. Blueprint 类和 C++ 类在 `UClass` 层面的区别？
- 这一部分和 MCP 直接相关：toolset 的参数和返回值 schema 来自 UFunction 和 UStruct 的反射信息（见 `30-mcp/03-writing-tools.md`）。

## 4. 启动与主循环（第 3 周）

| 阶段 | 位置 |
|---|---|
| 入口 | `Engine/Source/Runtime/Launch/Private/Windows/LaunchWindows.cpp:125` → `GuardedMain`（`Launch/Private/Launch.cpp:90`） |
| PreInit | `Engine/Source/Runtime/Launch/Private/LaunchEngineLoop.cpp:1407` / `:1737`（模块和插件加载阶段，`LoadingPhase` 就在这里起作用） |
| Init | `LaunchEngineLoop.cpp:4890` |
| 每帧 | `FEngineLoop::Tick` `LaunchEngineLoop.cpp:5729` → `UEditorEngine::Tick`（`Editor/UnrealEd/Private/EditorEngine.cpp:1813`）或 `UGameEngine::Tick`（`Runtime/Engine/Private/GameEngine.cpp:1772`）→ `UWorld::Tick`（`Runtime/Engine/Private/LevelTick.cpp:1505`） |
| Actor 生命周期 | `AActor::DispatchBeginPlay` `Runtime/Engine/Private/Actor.cpp:4776` |

练习：在上面这些位置打断点，启动编辑器并进入 PIE，画出时序图。

**线程模型**：Game Thread、Render Thread、RHI Thread，以及 Task Graph / UE::Tasks（`Core/Public/Async/TaskGraphInterfaces.h`、`Core/Public/Tasks/Task.h`）。MCP 工具执行在哪个线程上，直接决定工具能做什么（见 MCP 专题）。

## 5. 渲染（第 4 周）

- 分层：`RHI`（`Runtime/RHI/Public/RHI.h`）→ `RenderCore` / RDG（`Runtime/RenderCore/Public/RenderGraphBuilder.h`）→ `Renderer`
- 主入口：`Engine/Source/Runtime/Renderer/Private/DeferredShadingRenderer.cpp:1725`（`FDeferredShadingSceneRenderer::Render`）
- 子系统：`Renderer/Private/Nanite`、`Renderer/Private/Lumen`；着色器在 `Engine/Shaders/Private`
- 工具：RenderDoc 插件、`r.` 控制台变量、`ProfileGPU`

## 6. 调试与性能（第 5 周）

- **Unreal Insights**（`Engine/Source/Developer/TraceInsights`）+ `-trace=cpu,gpu,frame`
- `stat unit / stat game / stat gpu`；`Core/Public/Stats/Stats.h`
- 自动化测试：Session Frontend → Automation；`FunctionalTesting`
- 5.9 新增的 agent 辅助：`Engine/Extras/AgentTools/`（`ue_log_digest.py`、`ue_crash_triage.py`、`ue_trace_top.py`），另有 `Engine/Source/Programs/UnrealInsightsMCP`，可以用 MCP 查询 Trace

## 7. 改引擎的纪律（第 6 周）

- 改动尽量做成**插件**，不直接改 Runtime 核心模块，以降低升级合并成本。
- 改引擎代码时保留 Epic 的版权头（EULA 第 9 节）。
- 每次改动都配一个自动化测试或可复现的命令行。
- 读 MCP 插件源码是一个很好的“中等规模插件”范例：Runtime/Engine/Editor 三模块分层，配有测试模块。
