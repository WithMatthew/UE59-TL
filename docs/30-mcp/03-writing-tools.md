# 03 写自己的工具

把功能暴露给 MCP 有三条路。**团队里优先用 A（Toolset）**：它同时服务于 MCP、引擎内的 AI Assistant（EDA）、MCPClientToolset，以及 Blueprint/Python 里的 `UToolsetRegistry::ExecuteTool`，并且受项目级 allow/block 名单约束。

| 路径 | 适用 | 受 ToolsetRegistry 名单约束 | 示例 |
|---|---|---|---|
| A. Toolset（C++ 或 Python） | 绝大多数编辑器、游戏功能 | ✅ | `Engine/Plugins/Experimental/Toolsets/*` |
| B. 直接注册 `IModelContextProtocolTool` | 只想在 MCP 上暴露、需要自定义 schema 或流式进度 | ❌ | `LiveDebugViewMcp`、`UnrealCanvasBridge` |
| C. `IModelContextProtocolResourceProvider` | 暴露可读取、可订阅的“资源”（状态快照） | ❌ | 编辑器内置的 selection 资源 |

## A1. Python Toolset（最快，不需要编译）

完整示例：`examples/McpLab/Plugins/McpLabToolset/Content/Python/mcplab_toolset/toolsets/level_tools.py`。照抄的引擎模式：
`Engine/Plugins/Experimental/Toolsets/ConversationToolset/Content/Python/`（`init_unreal.py` → `Registration([...]).register()`）。

规则（出自 `Engine/Plugins/Experimental/ToolsetRegistry/Content/Python/toolset_registry/__init__.py:51-84`）：
- 类用 `@unreal.uclass()` 修饰，继承 `unreal.ToolsetDefinition`。Toolset 本质上是 Blueprint Function Library，所以工具必须是 `@staticmethod`。
- 方法用 `@toolset_registry.tool_call(mode=unreal.ToolAccessMode.READ|WRITE|EXECUTE, meta={...})` 修饰。**不写 mode 就是 EXECUTE**。
- 参数和返回值**必须有类型注解**。输入输出可以用 `@unreal.ustruct()`；`meta={'ToolTip':..., 'ClampMin':..., 'ClampMax':...}` 会进入 JSON schema（见 `toolset_registry/tests/demo_toolset.py`）。
- docstring（摘要 + Args + Returns）就是 agent 看到的工具说明。**这是 prompt engineering，不只是注释。**
- 抛异常 → 变成 tool error。注意：只有在 Game Thread 上调用时，错误才能被正确捕获。
- 支持 `async def`（例如 `execute_python` 就是 async 的），适合需要等待的操作。
- **只在编辑器（`GIsEditor`）里可用**，打包游戏中 Python toolset 会被跳过（`FunctionLibraryToolset.cpp:162-171`）。
- **命名**：toolset 名 = `<Python 模块点路径>.<类名>`（`FunctionLibraryToolset.cpp:498-537`）。C++ 的 toolset 名是 `<模块名>.<类名>`，例如 `EditorToolset.ActorToolset`。工具全名是 `<toolset>.<tool>`。
- 热重载：`toolset_registry.reload_module(module)`，然后执行 `ModelContextProtocol.RefreshTools`。

可选的进阶写法：
```python
@unreal.ufunction(override=True, meta={'AIIgnore': ''})
def is_toolset_hidden(self, provider) -> bool:
    return provider.is_restricted()   # 在“受限宿主”中隐藏整个 toolset（见 05 章 permission provider）
```

## A2. C++ Toolset

`Engine/Plugins/Experimental/ToolsetRegistry/Source/ToolsetRegistry/Public/ToolsetRegistry/ToolsetDefinition.h:19-32`（下面是**按接口写的示意代码，没有编译过**，以真实例子为准）：

```cpp
// MyToolset.h   (Build.cs: PrivateDependencyModuleNames.Add("ToolsetRegistry"))
UCLASS()
class UMyToolset : public UToolsetDefinition
{
    GENERATED_BODY()
public:
    /** Returns the number of actors in the editor world. (这段注释就是工具描述) */
    UFUNCTION(meta = (AICallable, AIAccessMode = "Read"))
    static int32 CountActors();
};

// 模块 StartupModule()：
UToolsetRegistry::RegisterToolsetClass(UMyToolset::StaticClass());
```

- `AICallable` 表示仅编辑器可用；`AIRuntimeCallable` 表示 cooked/运行时也可以调用（需要 manifest 烘焙，`ManifestBaker.cpp`）。
- 真实例子：`Engine/Plugins/Experimental/Toolsets/AIModuleToolset/Source/AIModuleToolset/Private/AIModuleToolset.cpp:11-15`；Shell 工具的声明见 `Toolsets/ShellToolset/Source/ShellToolset/Public/ShellToolset.h:91-115`。
- 引擎模块（不依赖插件）可以通过 `Engine/Source/Runtime/ToolsetCore` 里的 `IToolsetProvider` + `UE::Toolset::FToolsetRegistration` 声明工具，例如 `Engine/Source/Runtime/Engine/Private/Console/ConsoleSubsystem.h`。
- 长任务可以返回 `UToolCallAsyncResult*` 的子类（参考 ShellToolset）。

## B. 直接注册 MCP Tool（C++）

`Engine/Plugins/Experimental/ModelContextProtocol/Source/ModelContextProtocol/Public/IModelContextProtocolTool.h:25-119`：
- 必须实现：`GetName()`、`GetDescription()`；然后实现 `Run(Params)` 或 `RunAsync(RequestId, Params, OnComplete)` 二者之一（`OnComplete` **必须且只能调用一次**，可以在任意线程调用）。
- 可选：`GetInputJsonSchema()`、`GetOutputJsonSchema()`、`GetAnnotations()`、`CancelAsync()`。
- 注册：`IModelContextProtocolModule::GetChecked().AddTool(...)`，**并且要在 `OnRefreshTools()` 回调里重新添加**，因为 `RefreshTools()` 会先清空所有工具。真实写法见 `Engine/Plugins/Experimental/LiveDebugViewMcp/Source/LiveDebugViewMcp/Private/LiveDebugViewMcpModule.cpp:25-47`。
- 返回值辅助函数在 `ModelContextProtocolToolResults.h:59-120`：`MakeTextResult / MakeImageResult / MakeStructuredContentResult / MakeErrorResult ...`；Engine 模块另有 `MakeImageResult(UTexture2D*)`。
- 命名：1–128 个字符，字符集 `[A-Za-z0-9_.-]`；同名（不区分大小写）会被拒绝。

## C. Resource Provider

`IModelContextProtocolResourceProvider.h:22-42`：实现 `ListResources` / `ReadResource`，在 Game Thread 上 `AddResourceProvider`；状态变化时广播 `OnResourceChanged(Uri)`，订阅者会收到 `notifications/resources/updated`（需要 2026-07-28 协议 + `subscriptions/listen`）。
参考：`ModelContextProtocolEditor/Private/ModelContextProtocolSelectionResourceProvider.cpp`。

## 工具设计清单（团队评审用）

1. **mode 是否正确？** 只读就标 READ，改资产或关卡标 WRITE，能做任意事（执行代码、进程、网络）的标 EXECUTE。**不要漏标**，漏标默认就是 EXECUTE，会让权限策略失效。
2. **粒度**：一次调用对应一次逻辑变更，对应一个 Undo 步骤（`ScopedEditorTransaction` / `FScopedTransaction`）。框架**不会**自动替你包事务。
3. **有界**：返回列表要有上限；耗时操作要异步；不要在工具里弹模态框（registry 调用期间会设置 `GIsRunningUnattendedScript`，模态框被抑制，`ToolsetRegistry.cpp:52-82`）。
4. **输入校验**：范围、路径（`UToolsetLibrary::ValidateAssetPath / IsPathWritable`）、类白名单（`IsClassAllowed`）。
5. **可追踪**：agent 创建的对象打上统一标记（McpLab 用 actor tag `agent`）。
6. **描述**：docstring 写清楚前置条件、单位、副作用，以及“应当先调用哪个工具”。
7. **测试**：Python 用 `unittest`，通过 `register_test_runner(...)` 挂到自动化测试（见 `ConversationToolset/Content/Python/init_unreal.py`）；C++ 用 Automation Spec。
