# Week 2 笔记

## 第 2 课（2026-12-13，重新开始）：Gameplay Framework + 反射（用 MCP 观察）

### 准备：VS 打开 McpLab
- 生成解决方案：`Engine\Build\BatchFiles\GenerateProjectFiles.bat -project="...\McpLab.uproject" -game -engine`
  - 直接运行 `UnrealBuildTool.exe` 会失败：UBT 需要 .NET 10，系统里没装；批处理会改用引擎自带的 .NET。
  - 生成结果：`McpLab.sln` / `McpLab.slnx`（已加入 `.gitignore`）。
- 编辑器开着并占用 MCP 8111 端口时，**用 Attach to Process，不要按 F5**。F5 会再启动一个编辑器，抢同一个端口。

### Part 1：谁生成了玩家？
预测：`GlobalDefaultGameMode=/Script/McpLab.McpLabGameMode`（`Config/DefaultEngine.ini`）→ `DefaultPawnClass = AMcpLabPawn`。

生成链（源码，`Engine/Source/Runtime/Engine/Private/GameModeBase.cpp`）：
```
PostLogin :1002 → HandleStartingNewPlayer :1069（非旁观者才继续）→ RestartPlayer :1242
→ SpawnDefaultPawnFor :1296 → SpawnDefaultPawnAtTransform :1226
   → GetDefaultPawnClassForController :1231 → SpawnActor<APawn> :1232
→ FinishRestartPlayer → Possess :1365 → BeginPlay
```

通过 MCP 读日志：`Engine.LogSubsystem.GetLogEntries {logCategory: "LogMcpLab"}`
```
[2026.12.13-11.03.37:923][951]LogMcpLab: McpLabPawn_0 BeginPlay: MaxSpeed=2400 (x2.0)
[2026.12.13-11.11.26:981][525]LogMcpLab: McpLabPawn_0 BeginPlay: MaxSpeed=2400 (x2.0)
[2026.12.13-11.45.02:321][140]LogMcpLab: McpLabPawn_0 BeginPlay: MaxSpeed=2400 (x2.0)
[2026.12.13-11.45.40:705][473]LogMcpLab: Lantern ON (toggle #1)
```
- 预测成立：生成的是 `McpLabPawn`，BeginPlay 执行了。
- `2400 = 1200 × 2`：`UFloatingPawnMovement` 构造函数里 `MaxSpeed = 1200.f`（`Engine/Private/FloatingPawnMovement.cpp:15`），`ADefaultPawn` 用这个类作为移动组件（`DefaultPawn.cpp:48`）。
- 3 次 PIE，每次都叫 `McpLabPawn_0`：每次 PIE 都会新建一个 World，名字计数器从 0 开始。
- 日志格式：`[UTC 时间][帧号]`。日志时间 11:45 对应本机 06:45（本机是 UTC-5）。第二个方括号是 `GFrameCounter % 1000`（`Core/Private/Misc/OutputDeviceHelper.cpp:29-31`），只是帧号的后三位，不能拿来算两行之间隔了多少帧。
- 待确认：按了几次 L（日志里只有 toggle #1）、VS 里看到的调用栈是什么样。

### Part 1b：让 agent 按 L（第一次尝试失败）
- 失败原因：Claude Code 是在 `C:\Users\ROG` 下启动的，读不到 `examples/McpLab/.mcp.json`。那个会话也没有 gate/audit hook，因为 hook 配置在 `examples/McpLab/.claude/settings.json`。
- 那个会话的建议是 `claude mcp add`（user scope），**不要这样做**。这会让任何目录下的会话都能连上编辑器，却不经过项目里的 policy hook。MCP 配置应该跟着项目走（`.mcp.json` + 项目级 hook）。
- Tool Search 开启时，客户端里**没有**名叫 `InputToolset` 的工具，只有 `mcp__unreal-mcp__call_tool`，具体调哪个由参数 `toolset_name="InputToolset.InputToolset"`、`tool_name="ApplyInput"` 决定。agent 如果只按工具名找，就会以为"没有这个工具"。

### Part 1c：让 agent 按 L（成功）
在 `examples/McpLab` 下的会话（session `f5791c8f`，就是第 1 课用的那个）里完成。审计日志记录：
```
11:58:07Z describe_toolsets [InputToolset.InputToolset, Engine.LogSubsystem]
11:58:22Z call_tool InputToolset.ApplyInput {entries:[{key:{keyName:"L"}, value:{x:1}}], durationSeconds:0}
11:58:31Z call_tool Engine.LogSubsystem.GetLogEntries {logCategory:"LogMcpLab", maxEntries:10}
```
- 返回 `bHasHandler=true, handledTicks=1`，日志多了 `[11.58.21:815] Lantern ON (toggle #1)`。这次 PIE 从 11:54:09 开始，所以计数是 1。
- **agent 的按键和人的按键走同一条路径**：都由 `BindKey(EKeys::L, ...)` 绑定的 `ToggleLantern` 处理。InputToolset 是往玩家输入里注入按键，不是直接调用 C++ 函数。
- 跨会话核对：agent 回答的内容和我这边通过 `mcp_call.py` 独立读到的日志、审计日志都对得上。

### 治理发现（审计日志复盘）
1. **"Live Coding NoChanges" 不是新的绕过**：`CompileLiveCoding` 那次调用发生在 09:24:09Z（本机 04:24），早于修复 commit `b9f0849`（04:27:47）。这正是第 1 课记录的 deny 规则写错问题。现在的 policy 会拒绝它（回归测试通过）。
2. **审计日志没有记录闸门的决定**：PostToolUse 只记"调用了什么"，不记 PreToolUse 的结果（allow / ask 后人批准 / deny）。所以从审计日志看不出 `ApplyInput` 是自动放行还是人点了允许。改进方向：gate 也写一条决定日志，用 session + 时间和审计记录关联起来。
3. **审计里的 `response` 是占位内容**："MCP tool ... started server-side task ... moved to the background as task ..."。这段文字**不在** UE 插件源码里，是 Claude Code 生成的。不过 UE 的 MCP 服务器实现了 2025-11-25 协议里的 **tasks** 能力（`ModelContextProtocol/Private/ModelContextProtocolUtils.cpp:931-940`，另有 `ModelContextProtocolTasksTests.cpp`）。（推断）客户端声明自己支持 tasks 后，服务器把 `tools/call` 作为 task 返回，Claude Code 再转到后台去轮询结果。所以即使是 25 ms 的调用也会显示成这样，和调用快慢无关。`mcp_call.py` 没有声明 tasks，所以拿到的是同步结果。
   - **更正 week1 的说法**："耗时 100–255 ms" 不是工具执行时间。`duration_ms` 来自 Claude Code 传给 hook 的事件（`ue-mcp-audit.ps1:23`），具体测的是什么还没确认（推断：是创建 task 的往返时间）。
   - 要拿到真实结果和耗时：用引擎侧的记录（`LogModelContextProtocol` 的 "Dispatching tool" 日志、ToolsetRegistry analytics），或者在审计 hook 里改为记录 task 完成时的结果（待研究）。
4. （第 2 课后来又发现）**policy 漏洞**：`AnimationAssistantToolset.SequencerDirectorToolset.GetOrCreateDirectorBlueprint` 的 accessMode 是 **write**，但它的名字匹配 allow 规则 `\.(Get|...)[A-Za-z]*$`，会被自动放行。已修复：allow 规则改为 `(Get|...)(?!OrCreate|OrAdd|AndSet)`，并新增用例，现在共 35 个，全部通过。根本问题是按名字猜读写不可靠，更稳的做法是让 gate 按 `describe_tools` 返回的 `accessMode` 判断（待做）。
5. policy 回归测试新增 4 个真实工具名：`ApplyInput`、`IsInputApplied`（ask）、`GetLogEntries`（allow）、`SetVerbosity`（ask），共 29 个用例，全部通过。

### Part 2：schema 看不出能不能写
- 生成 schema 时只按 `CPF_Edit` 筛选（`ToolsetRegistry/Private/ToolsetRegistry/ToolsetJson.cpp:60`）。`Visible*` 说明符也带 `CPF_Edit`，再加上 `CPF_EditConst`（UHT：`EpicGames.UHT/Specifiers/UhtPropertyMemberSpecifiers.cs:77`，`VisibleInstanceOnly` = Edit | EditConst | DisableEditOnTemplate）。所以只读属性也会出现在 schema 里，schema 里没有 readOnly 字段。
- agent 的结论：只看 schema 判断不了能不能写，description 里出现说明符只是因为我们的注释正好写了。结论正确。

### Part 3：通过 MCP 写属性（4 条预测全部成立）
PIE 实例路径：`/Temp/UEDPIE_0_Untitled_1.Untitled_1:PersistentLevel.McpLabPawn_0`

| # | 操作 | 结果 | 拦截位置 |
|---|---|---|---|
| A | 原生 CDO `speedMultiplier=3` | 拒绝："class default data for 'McpLabPawn', which is not a Blueprint class" | `EditorToolset/Private/ObjectToolset.cpp:157-163` |
| B | PIE 实例 `speedMultiplier=50` | 拒绝："takes a number from 0.1 to 10, got 50" | `JsonUtilities/Private/JsonObjectConverter.cpp:816-848` |
| C | PIE 实例 `toggleCount=99` | 拒绝："'toggleCount' is read-only" | `ToolsetLibrary.cpp:158` → `ToolsetErrorReporting.cpp:257/302` → `PropertyEditor/Private/PropertyAccessCheck.cpp:122`。`CPF_EditConst` 视为只读（`PropertyAccessUtil.h:105`），和 Details 面板用同一套检查 |
| D | PIE 实例 `speedMultiplier=5` | 写入成功；回读 `speedMultiplier=5`，`MovementComponent0.maxSpeed=2400` | — |

- **D 的要点：改属性只改数据，不触发逻辑**。倍率只在 `BeginPlay` 里乘一次。
- 更正 agent 的两处说法：
  1. "VisibleInstanceOnly 没有 CPF_Edit" 不对：它**有** `CPF_Edit`，是 `CPF_EditConst` 让它只读。
  2. "重启 PIE 就能生效" 不对：PIE 实例上的改动在停止 PIE 时就丢了，重启后倍率回到默认的 2.0。要持久生效，得改 BP 子类的 CDO 或关卡里放置的实例；要立即生效，得写 C++ 响应属性变化（见 Part 3b）。
- B 的报错末尾有一句 `expected shape: 0`，提示不太对，容易让 agent 误解（引擎报错文案的小毛病，记一笔）。
- 新的管控点：`ToolsetRegistrySettings` 的 `SetObjectPropertiesBlockedClasses` / `SetObjectPropertiesBlockedProperties`（`ToolsetRegistry/Public/ToolsetRegistry/ToolsetRegistrySettings.h:50-59`），按 "类名.属性名" 正则禁止 agent 写指定属性。
- MCP 写属性也会触发编辑器的属性变化通知：`ToolsetLibraryImpl.cpp:160/176` → `PropertyAccessUtil::EmitPostChangeNotify` → `ChangedObject->PostEditChangeChainProperty`（`CoreUObject/Private/UObject/PropertyAccessUtil.cpp:796`）。所以在 C++ 里 override `PostEditChangeProperty`，MCP 改值后就能立即生效（待验证）。

### Part 4：通过 MCP 建 BP 子类（第 1 步，预测全部成立）
agent 调用的顺序：`Create` → `AddEvent("OnLanternToggled")` → `FindNodeReferences` → `CreateNode` ×2 → `ConnectPins` ×3 → `CompileBlueprint` → `GetNodeInfos`；然后 `Create(BP_McpLabGameMode)` → `ObjectToolset.SetProperties(defaultPawnClass)`。
```
[Event OnLanternToggled] K2Node_Event_3
   then ──► execute [Print String] K2Node_CallFunction_0
   bIsOn ──► InBool [To String (Boolean)] K2Node_CallFunction_1 ──ReturnValue──► InString
```
- 节点引用的写法：`entry self.OnLanternToggled`、`KismetSystemLibrary.PrintString`、`KismetStringLibrary.Conv_BoolToString`。`CompileBlueprint` 返回 `[]` 表示没有错误也没有警告。
- 改 **BP** 的 CDO（`Default__BP_McpLabGameMode_C`）成功；改原生类的 CDO 会被拒绝（Part 3 A）。
- 两个资产都**还没保存**：我这边用 `AssetToolset.IsDirty {assetPath:"/Game/McpLab/BP_McpLabPawn"}` 查到两个都是 `true`，磁盘上 `Content/` 里也还没有 `McpLab/` 目录。
- BP 访问不到 `Lantern`：`ListVariables` 在 McpLabPawn 这一层只列出 `SpeedMultiplier`、`LanternColor`；`FindNodeReferences("Lantern")` 里也没有 `self.Lantern`。
  - 只有 `BlueprintReadOnly` / `BlueprintReadWrite` 才会设 `CPF_BlueprintVisible`（`UhtPropertyMemberSpecifiers.cs:113`）。
  - private 成员加 `BlueprintReadOnly` 时，UHT 会报错，除非同时写 `meta=(AllowPrivateAccess="true")`（`:127-129`）。
  - 结论：BP 能看到什么，由 C++ 决定；MCP 编辑 BP 时也受同样的限制。`ToggleLantern` / `IsLanternOn` 就是 C++ 给 BP 留的接口。
- 待完成：人工保存资产，把 Default GameMode 切到 `BP_McpLabGameMode`，然后运行 PIE 验证。

### Part 4 第 2 步：保存时弹出的是 "Save Level As"（和预期不一样）
- 按 Save All 会保存**所有**未保存的包，其中包括 `/Temp/Untitled_1` 这个临时关卡。它还没有正式路径，所以先弹出 Save Level As。这个对话框只列出关卡资产，所以 `/Game/McpLab` 里的两个 BP 没显示出来，看起来像空文件夹，其实 BP 还在。
- **MCP 边界实测**：对话框开着时，我调用 `IsDirty` 被引擎直接拒绝：`Not run: the Unreal Editor is running a slow task, which blocks editor tools. This call made no changes.`
  - 源码：`ModelContextProtocol/Private/ModelContextProtocolServer.cpp:364-369`（工具调用被拒绝，返回 tool error），`:212-219`（其他请求返回 JSON-RPC error，`reason=slowTaskInProgress|modalDialogOpen`）。
  - 报的是 slow task 而不是 modal：保存流程本身在一个 slow task 里运行，对话框是在这个 slow task 里弹出的，引擎优先报 slow task（见 `:212` 的注释）。
  - 对比第 1 课：调试器断住游戏线程时，MCP 调用会**挂起**直到恢复；有模态框或 slow task 时，MCP 会**立即拒绝**，并明确说明 "made no changes"。后一种对 agent 更友好，agent 知道可以安全重试。
- 处理：取消对话框，只保存两个 BP（Content Browser 里选中后右键 → Save）。临时关卡先不存：开放世界关卡用 OFPA，保存时每个 Actor 会写一个单独的文件。
- 结果（08:49）：`IsDirty` 两个都变成 `false`，磁盘上出现 `Content/McpLab/BP_McpLabPawn.uasset`（47 KB）和 `BP_McpLabGameMode.uasset`（21 KB）。

### Part 4 第 3 步：PIE 里没出现 true/false（排查记录）
现象：按 L 时只有 C++ 的 `Lantern ON/OFF (toggle #N)`，`LogBlueprintUserMessages` 为空。

用 MCP 逐层排查：
1. `DefaultEngine.ini` 已经变成 `GlobalDefaultGameMode=/Game/McpLab/BP_McpLabGameMode.BP_McpLabGameMode_C`，日志里也有 `LogLoad: Game class is 'BP_McpLabGameMode_C'`，**GameMode 切换成功**。
2. 但 BeginPlay 打出来的是 `McpLabPawn_0`，生成的是 C++ 类，**不是 BP Pawn**。编辑器关卡里也没有预先放置的 Pawn。
3. BP GameMode 的 **CDO**：`defaultPawnClass = BP_McpLabPawn_C`，是对的。
4. PIE 里的 GameMode **实例** `BP_McpLabGameMode_C_0`：`defaultPawnClass = /Script/McpLab.McpLabPawn`，**和 CDO 不一致**。

原因（实测 + 源码推断）：
- BP 类生成实例时，`DefaultPawnClass` 这种**由原生父类声明的属性**，只有出现在 `CustomPropertyListForPostConstruction` 里，才会从 CDO 复制到实例。这个列表是把 BP CDO 和原生父类 CDO 逐个属性比较后生成的（`Engine/Private/BlueprintGeneratedClass.cpp:1211-1235`，注释见 `:1226`）。
- 这个列表只在加载、编译时重建（`:749`、`:913`；`KismetCompiler.cpp:5128/5442`），或者在 `FBlueprintEditorUtils::MarkBlueprintAsModified` 里重建（`BlueprintEditorUtils.cpp:1938-1974`，注释是 "the CDO was probably modified. Regenerate the post construct property list"）。在 Details 面板里改 BP 默认值会走这条路径。
- agent 是在 BP **编译之后**，用 `ObjectToolset.SetProperties` 直接改的 CDO，而这条路径**不会调用** `MarkBlueprintAsModified`（ObjectToolset.cpp / ToolsetLibrary*.cpp 里搜不到）。所以列表还是旧的：里面没有 `DefaultPawnClass`。实例生成时保留了 C++ 构造函数设的值 `AMcpLabPawn`。
- 引擎在别处也提到过这类问题："a template was mutated without calling UpdateCustomPropertyListForPostConstruction"（`BlueprintGeneratedClass.cpp:1349`）。
- 隐蔽之处：资产保存后 CDO 的值是对的。（推断，未测试）重启编辑器时，加载会重建列表（`:749/:913`），问题应该会消失；在 Details 面板里改值会走 `MarkBlueprintAsModified`，应该也不会出现这个问题。

教训：
- **agent 的回读验证读错了对象**：它读的是 CDO，PIE 实际用的是实例。验证要看真正起作用的地方（PIE 实例、日志里的类名），不能只看写进去的地方。
- 通过 MCP 改 BP 默认值以后，应该**再编译一次** BP（`CompileBlueprint`）。可以写进项目 Skill 或 Instructions。
- 实测部分：CDO 和实例的值不一致，编译后恢复正常。推断部分：`SetProperties` 没有调用 `MarkBlueprintAsModified`，依据只是在 ObjectToolset.cpp / ToolsetLibrary*.cpp 里没搜到。向上游反馈之前，先在受管控的会话里按"新建 BP → SetProperties 改 CDO → 运行 PIE（不编译）"完整复现一次。

修复后（编译一次 BP_McpLabGameMode 并保存）：
- BeginPlay 变成 `BP_McpLabPawn_C_0`（14:04:27、14:05:05），修复前 13:57:17 那次还是 `McpLabPawn_0`。13:57 那次 PIE 用的确实是 C++ Pawn，这一点 agent 没能确认，我从日志里查到了。
- 屏幕上出现 true/false。日志里每次按 L 都是**同一帧**，C++ 那行在前，BP 那行在后：
```
[14.04.37:444][934] LogMcpLab: Lantern ON (toggle #11)
[14.04.37:444][934] LogBlueprintUserMessages: [BP_McpLabPawn_C_0] true
```
- `BlueprintImplementableEvent` 是同步调用：C++ 调用 `OnLanternToggled(bNewOn)` 时，BP 的事件图在同一个调用栈里执行完，再返回 C++。
- PrintString 写进日志时会在前面加上 `[对象名]`，agent 可以靠它区分是哪个实例打印的。

### 第 2 课小结：我现在能解释什么
- 按下 Play 后，Pawn 是这样来的：ini 指定 GameMode → `PostLogin` → `RestartPlayer` → `GetDefaultPawnClassForController` → `SpawnActor` → `Possess` → `BeginPlay`。
- UHT 反射数据是 Details 面板、Blueprint 和 MCP 的共同来源：注释变成 description，ClampMin/Max 变成 minimum/maximum，属性名变成小驼峰；`BlueprintReadOnly/ReadWrite` 决定 BP 能不能访问；`EditConst` 决定能不能写。
- MCP 写操作要过的**检查**和 Details 面板一样（范围、只读、原生类的 CDO 不能改），也会触发 `PostEditChangeChainProperty`。但**副作用不完全一样**：Details 面板改 BP 默认值时会刷新 BP 类的缓存，MCP 的 `SetProperties` 不会（Part 4 第 3 步）。
- agent 可以完成一整套"C++ 写底层、BP 写表现"的流程：建 BP、实现事件、连节点、编译、设默认值、在 PIE 里按键、读日志验证。
- 治理：审计日志记不到闸门的决定和真实结果；有模态框或 slow task 时 MCP 会直接拒绝调用；改 BP 的 CDO 后必须重新编译。

### 还解释不了 / 待办
- ~~Part 3b~~ 已完成。
- 上次 PIE 里第二次按 L 为什么没出日志；VS 里看到的调用栈（待你补充）。
- `SetProperties` 改 BP 的 CDO 后，清单 `CustomPropertyListForPostConstruction` 没有刷新，这是不是上游已知问题。

### 审批疲劳（第 2 课最真实的治理结论）
- 我问 Part 1–4 里哪些调用弹过窗，你的回答是："收到了很多 ask，但具体是哪些操作已经不记得了。" Part 3 和 Part 4 大约有 15 次写操作需要人工批准。
- 也就是说：**人记不住批准过什么，审计日志里又没有这条信息**。ask 本来是要人把关，弹得多了就变成机械地点"允许"，事后也没法追溯。
- 补救（已实现，**待实测**）：
  - `ue-mcp-gate.ps1` 每次判定都写一行到 `%LOCALAPPDATA%\ue-mcp-audit\decisions.jsonl`（session、tool_use_id、工具全名、判定、命中的规则）；`ue-mcp-audit.ps1` 也开始记录 `tool_use_id`。
  - `scripts/Show-McpDecisions.ps1` 把两份日志按 `tool_use_id` 对起来，每次调用归为 auto / approved / not-run / denied 之一。ask 之后有 PostToolUse 记录就算"人批准了"，没有就算"被拒绝或执行失败"（推断，待验证）。
  - `Test-McpPolicy.ps1` 新增一项检查，确认决定日志写入正确，用的是临时目录，不会写进真实日志。
  - 未验证：Claude Code 传给 hook 的事件里到底有没有 `tool_use_id`；工具执行失败时 PostToolUse 还会不会触发。
- 减少疲劳的方向：先在受控环境里观察哪些写操作真的需要人看，比如 BP 编辑在可撤销的场景下可以放宽、`SaveAsset` 必须人工；再按 `accessMode` 和风险分级，而不是对所有写操作都弹窗。

#### 实测（14:26）：决定日志
| gate 判定时间 | 判定 | 工具 | PostToolUse 时间 | 报告结果 | 游戏日志 |
|---|---|---|---|---|---|
| 14:26:01.7 | allow | GetLogEntries | 14:26:02.3 | auto | — |
| 14:26:16.6 | ask | ApplyInput | 14:26:28.6 | approved | 14:26:28.377 Lantern ON #1 + BP true |
| 14:26:41.6 | ask | ApplyInput | 14:26:44.3 | approved | 14:26:44.060 Lantern OFF #2 + BP false |
- ✅ Claude Code 的 PreToolUse 和 PostToolUse 事件里**都有 `tool_use_id`**（`toolu_...`），两份日志能对上。
- 第 3 步原计划要点"拒绝"，**实际上我点了同意**，事先明确知道这一步要拒绝也还是点了。这是审批疲劳的直接证据：弹窗连着来时，点"同意"会变成肌肉记忆。所以 "not-run" 这一类还没测到。
- **两条日志的时间差就是人的审批延迟**：第一次 12 秒，第二次 3 秒。才两次弹窗，就能看出越点越快。团队可以拿这个指标衡量审批疲劳。
- **发现：`examples/McpLab/.claude/settings.local.json` 里有 `"allow": ["mcp__unreal-mcp__call_tool"]`**（04:21 写入，第 1 课时有人在弹窗里选了"不再询问"）。
  - 开着 Tool Search 时，这一条等于**放行全部 toolset 工具**。
  - 实测：有这条 allow 规则时，hook 返回 `ask` 仍然会弹窗，hook 返回 `deny` 仍然会拦截，所以现在还安全。
  - 风险：只要 gate hook 被删掉、改坏，或者在别的地方启动会话却没带上 hook，所有调用就都会自动执行。`onFailure: block` 只能防 hook 崩溃，防不了 hook 根本不存在的情况。
  - 建议：删掉这条规则（hook 正常时它是多余的），团队用 managed settings 禁止用户自己加这条规则。
  - **已删除**（2026-12-13）：`settings.local.json` 里的 allow 已清空。
- "not-run"（人点了拒绝）这一类**决定不再补测**，标为未验证：推断被拒绝的调用不会触发 PostToolUse。

### Part 3b：PostEditChangeProperty 让 MCP 写入立即生效
- 代码：`McpLabPawn.h/.cpp`。`BeginPlay` 记下 `BaseMaxSpeed`；`ApplySpeedMultiplier()` 重新计算速度；`#if WITH_EDITOR` 里 override `PostEditChangeProperty`，只处理 `HasActorBegunPlay()` 的实例，用 `GetMemberPropertyName()` 配合 `GET_MEMBER_NAME_CHECKED` 判断改的是哪个属性。
- 改 C++ 的正规流程（Live Coding 被 policy 禁用）：关闭编辑器（这次正常退出，没卡住）→ `Build.bat McpLabEditor Win64 Development -Project=...`（约 9 秒）→ `Start-McpEditor.ps1` 重启。
- 编译时 UBT 顺带重新编译了引擎模块 `UnrealEditor-NetCore.dll`（写在引擎目录下）。它在引擎仓库的 `.gitignore` 里，引擎仓库的 `git status` 没有变化。
- 父类 `AActor::PostEditChangeProperty`（`ActorEditor.cpp:151`）、`APawn::PostEditChangeProperty`（`Pawn.cpp:1153`）都调用了 `Super`；PIE 里不会重新执行构造脚本（推断：受 `ReregisterComponentsWhenModified` 控制）。

- **实测结果（14:49）**：
```
[14.48.01:317] BP_McpLabPawn_C_0 BeginPlay: MaxSpeed=2400 (x2.0)
[14.49.20:491] BP_McpLabPawn_C_0 PostEditChangeProperty: MaxSpeed=6000 (x5.0)
[14.49.37:823] BP_McpLabPawn_C_0 PostEditChangeProperty: LanternColor=(R=0,G=1,B=0,A=1)
```
  我独立回读：`...BP_McpLabPawn_C_0.MovementComponent0.maxSpeed = 6000`，`...Lantern.lightColor = {r:0,g:1,b:0,a:1}`。从 MCP 的 `SetProperties` 到 `PostEditChangeProperty` 这条路径**实测确认**。
  - 和 Part 3 的 D 对比：同样设 `speedMultiplier=5`，那次 `maxSpeed` 还是 2400，这次变成 6000。**"属性什么时候生效"由 C++ 决定**，MCP 只负责改值，并像 Details 面板一样发出属性变化通知。
- 重启后的验证"只重启不编译能修好 Part 4 的问题"**没能测成**：重启前已经编译过 BP_McpLabGameMode，这次区分不出是编译还是重启起的作用，仍是推断。
- Claude Code 会话（`f5791c8f`）在编辑器重启后还能继续调用 MCP，审批延迟又出现同样的规律：两次 `SetProperties` 分别等了约 15.8 秒和 2.8 秒（决定日志和审计日志的时间差，包含工具执行时间）。

### 旁支发现：0.0.0.0:1985 是 Trace 控制端口，不是 MCP
- 编辑器进程（PID 32976）监听两个端口：`127.0.0.1:8111`（MCP，只在本机）和 `0.0.0.0:1985`。
- 1985 是 TraceLog 的控制端口：`GControlPort = 1985`（`Engine/Source/Runtime/TraceLog/Private/Trace/Control.cpp:58`），Windows 下绑定 `sin_addr = 0` 即所有网卡（`Detail/Windows/WindowsTrace.cpp:186`）。
- 它接受 `SendTo <host>`、`Stop`、`ToggleChannels` 命令（`Control.cpp:289/323/330`）：局域网里能连上这个端口的人，可以让编辑器把 trace 数据发到任意主机。这和 MCP 无关，但在团队安全评估时应该一起列出来。（运行时行为未验证。）
