using UnrealBuildTool;

// 游戏目标：打包成独立游戏时使用（第 4 周打包时才会用到）。
public class McpLabTarget : TargetRules
{
	public McpLabTarget(TargetInfo Target) : base(Target)
	{
		Type = TargetType.Game;
		DefaultBuildSettings = BuildSettingsVersion.V8;
		IncludeOrderVersion = EngineIncludeOrderVersion.Unreal5_9;
		ExtraModuleNames.Add("McpLab");
	}
}
