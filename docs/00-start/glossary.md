# 术语表（UE ↔ 通用引擎概念）

| UE 术语 | 你熟悉的概念 | 说明 |
|---|---|---|
| UObject | 带反射的托管对象基类 | GC、序列化、反射、Blueprint 可见性的基础 |
| UHT (Unreal Header Tool) | 反射代码生成器 | 解析 `UCLASS/USTRUCT/UPROPERTY/UFUNCTION`，生成 `*.generated.h`；5.9 中是 C# 实现，位于 `Engine/Source/Programs/Shared/EpicGames.UHT` |
| UBT (Unreal Build Tool) | 构建系统 | `*.Build.cs`（模块）、`*.Target.cs`（目标），位于 `Engine/Source/Programs/UnrealBuildTool` |
| UAT (AutomationTool) | 打包/CI 脚本框架 | `RunUAT.bat BuildCookRun` |
| Module | 动态库/静态库单元 | 一个 `*.Build.cs` 对应一个模块 |
| Plugin | 可开关的模块+资产包 | `.uplugin` 描述，可以按项目启用 |
| Actor / Component | Entity / Component | Actor 可以放进关卡，Component 提供行为和渲染 |
| UWorld / ULevel | Scene / Sub-scene | World 持有 Level、Tick 和物理场景 |
| GameMode / GameState / PlayerController / Pawn | 规则 / 全局状态 / 输入与玩家代理 / 被控实体 | Gameplay Framework |
| Blueprint | 可视化脚本 + 资产类 | 本质是 UClass 资产，编译为字节码 |
| CDO | 类默认对象（原型） | 每个 UClass 有一个 Class Default Object |
| Cook | 资源离线烘焙 | 把编辑器资产转成平台格式 |
| PIE | 编辑器内运行 | Play In Editor，会复制 World |
| RHI / RDG | 图形 API 抽象 / 帧图 | Render Hardware Interface / Render Dependency Graph |
| Subsystem | 生命周期托管的单例 | Engine/Editor/GameInstance/World/LocalPlayer 五类 |
| Toolset（5.9） | 给 AI 调用的函数集合 | 由 ToolsetRegistry 注册，经 MCP 暴露给外部 agent |
