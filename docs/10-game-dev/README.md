# 10 Game Dev 轨

目标：4–6 周内能独立做出一个可以打包的小 demo，并清楚每个 Gameplay 类在框架中的职责。

## 阶段 1：编辑器与 Blueprint（第 1 周）

- 用 **Third Person** 模板（`<Engine>/Templates/TP_ThirdPerson`，C++ 版）建项目，玩 30 分钟，看它有哪些类和资产。
- Blueprint 基础：Event Graph、变量、函数、事件分发器（Event Dispatcher）、Construction Script。
- 练习：做一个可以拾取的物品（Overlap → 销毁 → 计分 → UI 显示）。

## 阶段 2：Gameplay Framework + C++（第 2 周）

| 类 | 职责 | 源码 |
|---|---|---|
| `UGameInstance` | 跨关卡存活的进程级对象 | `Engine/Source/Runtime/Engine/Classes/Engine/GameInstance.h` |
| `AGameModeBase` | 规则，只在服务器端存在 | `Engine/Source/Runtime/Engine/Classes/GameFramework/GameModeBase.h` |
| `APlayerController` | 玩家输入与“意志” | `Engine/Source/Runtime/Engine/Classes/GameFramework/PlayerController.h` |
| `AActor` / `UActorComponent` | 实体与组件 | `.../GameFramework/Actor.h`、`.../Components/ActorComponent.h` |

- **C++ 写底层、BP 写组合与调参**：在 C++ 中用 `UCLASS(Blueprintable)`、`UPROPERTY(EditAnywhere, BlueprintReadWrite)`、`UFUNCTION(BlueprintCallable)` 暴露，再在 BP 子类里配置。
- 输入用 **Enhanced Input**（`Engine/Plugins/EnhancedInput`）：Input Action + Mapping Context。
- 练习：把阶段 1 的拾取逻辑改成 C++ 基类 + BP 子类。

## 阶段 3：常用系统（第 3–4 周）

- Timer、Delegate（单播/多播/动态）、Gameplay Tags
- UMG（UI）、Subsystem（`UWorldSubsystem`、`UGameInstanceSubsystem`），用来替代全局单例
- 资产：Soft/Hard Reference、Asset Manager、Data Asset、Data Table
- 关卡：World Partition、Level Instance
- 打包：`RunUAT.bat BuildCookRun ...`（完整命令见 `Engine/Extras/AgentTools/ProjectTemplate/AGENTS.md`）

## 阶段 4：选一个进阶系统（第 5 周）

- **GAS**（`Engine/Plugins/Runtime/GameplayAbilities`）：技能、属性、效果，适合 RPG/ARPG
- **StateTree**：AI 与通用状态机
- **网络复制**：`Replicated` 属性、RPC、权威与预测。建议在 PIE 里用 2 个客户端测试。

## 与 MCP 结合的练习

- 让 agent 列出关卡里所有 Actor，按类统计；对照 Outliner 检查结果。
- 让 agent 批量修改一组 Actor 的属性，然后**在编辑器里 Undo**，验证事务性（详见 `30-mcp/04-boundaries.md`）。
- 让 agent 解释某个 Blueprint 的逻辑，你再自己打开核对。

## 推荐资料

- 官方文档 dev.epicgames.com/documentation（版本选 5.x）：*Gameplay Framework*、*Enhanced Input*、*Programming with C++*
- 模板工程源码：比教程更可信
