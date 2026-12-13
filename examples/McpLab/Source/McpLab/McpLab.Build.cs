using UnrealBuildTool;

// 一个 .Build.cs 定义一个模块。它决定这个模块依赖哪些引擎模块（头文件路径 + 链接）。
public class McpLab : ModuleRules
{
	public McpLab(ReadOnlyTargetRules Target) : base(Target)
	{
		PCHUsage = PCHUsageMode.UseExplicitOrSharedPCHs;

		// Public：头文件里用到的依赖（使用本模块的其他模块也会继承）
		// Engine 提供 AActor/APawn/AGameModeBase 及各类组件
		PublicDependencyModuleNames.AddRange(new string[] { "Core", "CoreUObject", "Engine", "InputCore" });
	}
}
