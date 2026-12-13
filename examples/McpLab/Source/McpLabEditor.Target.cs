using UnrealBuildTool;

// 编辑器目标：在编辑器里加载 McpLab 模块（UnrealEditor + UnrealEditor-McpLab.dll）。
// 设置值参照 Templates/TP_ThirdPerson/Source/TP_ThirdPersonEditor.Target.cs（5.9）。
public class McpLabEditorTarget : TargetRules
{
	public McpLabEditorTarget(TargetInfo Target) : base(Target)
	{
		Type = TargetType.Editor;
		DefaultBuildSettings = BuildSettingsVersion.V8;
		IncludeOrderVersion = EngineIncludeOrderVersion.Unreal5_9;
		ExtraModuleNames.Add("McpLab");
	}
}
