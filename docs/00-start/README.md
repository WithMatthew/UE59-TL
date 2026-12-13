# 00 起步

1. [roadmap.md](roadmap.md)：6 周学习计划
2. [setup.md](setup.md)：源码编译、建项目、编辑器速览
3. [glossary.md](glossary.md)：术语表（给有引擎经验、但没用过 UE 的人）

## 给“有引擎经验、无 UE 经验”的人的总体建议

- **先当用户，再当引擎开发者。** UE 的很多设计（UObject 反射、Blueprint、Actor/Component、资产管线）只有用过才知道为什么这么设计。第 1 周不要读渲染器源码。
- **把 UE 当成三层**：`Core/CoreUObject`（容器、反射、GC、序列化）→ `Engine`（World/Actor/Component/Tick/渲染前端）→ `Editor` + 插件。大多数“魔法”在 CoreUObject 和 UHT 生成的代码里。
- **用源码版引擎 + 调试器学习。** 你有源码，在 `LaunchEngineLoop.cpp` 打断点，比任何文档都快。
- **MCP 和 Python 自动化应该从第 1 周开始用**，作为探索引擎的工具（问 agent“这个关卡里有哪些 Actor”），而不是最后才学。
