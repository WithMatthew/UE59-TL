#include "McpLabPawn.h"

#include "McpLab.h"
#include "Components/InputComponent.h"
#include "Components/PointLightComponent.h"
#include "GameFramework/FloatingPawnMovement.h"
#include "InputCoreTypes.h"
#include "UObject/UnrealType.h"   // FPropertyChangedEvent（PostEditChangeProperty 用）

AMcpLabPawn::AMcpLabPawn()
{
	// 构造函数在“类默认对象”（CDO）上也会执行：这里只做组件创建和默认值，不要访问 World。
	Lantern = CreateDefaultSubobject<UPointLightComponent>(TEXT("Lantern"));
	Lantern->SetupAttachment(GetRootComponent());
	Lantern->SetRelativeLocation(FVector(60.0, 0.0, 0.0));
	Lantern->SetIntensity(8000.0f);
	Lantern->SetAttenuationRadius(1500.0f);
	Lantern->SetVisibility(false);
}

void AMcpLabPawn::BeginPlay()
{
	Super::BeginPlay();   // 一定要调用父类，否则 BeginPlay 链会断掉

	Lantern->SetLightColor(LanternColor);

	// MovementComponent 在 ADefaultPawn 里是 private 的，只能通过虚函数拿到，再 Cast 成具体类型。
	if (UFloatingPawnMovement* Movement = Cast<UFloatingPawnMovement>(GetMovementComponent()))
	{
		BaseMaxSpeed = Movement->MaxSpeed;   // 记下倍率作用前的速度，之后改倍率时从它重新计算
		ApplySpeedMultiplier(TEXT("BeginPlay"));
	}
}

void AMcpLabPawn::ApplySpeedMultiplier(const TCHAR* Reason)
{
	if (UFloatingPawnMovement* Movement = Cast<UFloatingPawnMovement>(GetMovementComponent()))
	{
		Movement->MaxSpeed = BaseMaxSpeed * SpeedMultiplier;
		UE_LOG(LogMcpLab, Log, TEXT("%s %s: MaxSpeed=%.0f (x%.1f)"), *GetName(), Reason, Movement->MaxSpeed, SpeedMultiplier);
	}
}

#if WITH_EDITOR
void AMcpLabPawn::PostEditChangeProperty(FPropertyChangedEvent& PropertyChangedEvent)
{
	Super::PostEditChangeProperty(PropertyChangedEvent);

	// Details 面板和 MCP 的 SetProperties 都会走到这里：
	// ToolsetLibraryImpl.cpp → PropertyAccessUtil::EmitPostChangeNotify → PostEditChangeChainProperty → PostEditChangeProperty。
	// 用 MemberProperty：改 LanternColor.R 这种结构体字段时，Property 是 R，MemberProperty 才是 LanternColor。
	const FName Changed = PropertyChangedEvent.GetMemberPropertyName();

	// 只有正在运行的实例（PIE）才需要立刻生效；CDO、编辑器里放置的 Actor 在 BeginPlay 时会自然用上新值。
	if (!HasActorBegunPlay())
	{
		return;
	}

	if (Changed == GET_MEMBER_NAME_CHECKED(AMcpLabPawn, SpeedMultiplier))
	{
		ApplySpeedMultiplier(TEXT("PostEditChangeProperty"));
	}
	else if (Changed == GET_MEMBER_NAME_CHECKED(AMcpLabPawn, LanternColor))
	{
		Lantern->SetLightColor(LanternColor);
		UE_LOG(LogMcpLab, Log, TEXT("%s PostEditChangeProperty: LanternColor=%s"), *GetName(), *LanternColor.ToString());
	}
}
#endif

void AMcpLabPawn::SetupPlayerInputComponent(UInputComponent* PlayerInputComponent)
{
	Super::SetupPlayerInputComponent(PlayerInputComponent);   // 保留 ADefaultPawn 的 WASD/鼠标移动

	// 直接绑定按键（不依赖 Input Action 资产）。第 2 周会换成 Enhanced Input 的正式做法。
	PlayerInputComponent->BindKey(EKeys::L, IE_Pressed, this, &AMcpLabPawn::ToggleLantern);
}

void AMcpLabPawn::ToggleLantern()
{
	const bool bNewOn = !Lantern->IsVisible();
	Lantern->SetVisibility(bNewOn);
	++ToggleCount;

	UE_LOG(LogMcpLab, Log, TEXT("Lantern %s (toggle #%d)"), bNewOn ? TEXT("ON") : TEXT("OFF"), ToggleCount);

	OnLanternToggled(bNewOn);   // 调用 Blueprint 实现（没有实现时什么也不做）
}

bool AMcpLabPawn::IsLanternOn() const
{
	return Lantern && Lantern->IsVisible();
}
