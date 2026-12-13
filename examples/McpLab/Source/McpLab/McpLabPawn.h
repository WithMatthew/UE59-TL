#pragma once

#include "CoreMinimal.h"
#include "GameFramework/DefaultPawn.h"
#include "McpLabPawn.generated.h"   // 必须是最后一个 include：UHT 生成的反射代码

class UPointLightComponent;

/**
 * 第 2 课的 Pawn：在 ADefaultPawn（会飞、有碰撞球和球形网格）的基础上，加一盏“提灯”。
 *
 * 反射宏速查：
 *   UCLASS      让这个类进入反射系统（GC、序列化、Blueprint、Details 面板、MCP schema 都依赖它）
 *   UPROPERTY   让成员可被 GC 追踪 / 序列化 / 在编辑器或 Blueprint 中可见
 *   UFUNCTION   让函数可被 Blueprint / Python / 控制台调用（MCP 只调用 toolset 类上的 UFUNCTION，普通 Actor 的函数不会自动变成工具）
 *   GENERATED_BODY()  展开为 UHT 生成的样板代码（StaticClass()、构造辅助等）
 */
UCLASS(Blueprintable)   // Blueprintable：允许在编辑器里以它为父类创建 Blueprint 子类
class MCPLAB_API AMcpLabPawn : public ADefaultPawn
{
	GENERATED_BODY()

public:
	AMcpLabPawn();

	/** 飞行速度倍率。EditAnywhere = 在 Details 面板中可编辑；ClampMin/Max 会限制输入范围。 */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "McpLab", meta = (ClampMin = "0.1", ClampMax = "10.0"))
	float SpeedMultiplier = 2.0f;

	/** 提灯颜色。 */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "McpLab")
	FLinearColor LanternColor = FLinearColor(1.0f, 0.75f, 0.4f);

	/** 开关提灯。BlueprintCallable = Blueprint 里能当节点调用；绑定在 L 键上。 */
	UFUNCTION(BlueprintCallable, Category = "McpLab")
	void ToggleLantern();

	/** 提灯是否点亮。BlueprintPure = 无副作用的取值节点（没有执行引脚）。 */
	UFUNCTION(BlueprintPure, Category = "McpLab")
	bool IsLanternOn() const;

protected:
	/**
	 * 由 Blueprint 子类实现的事件：C++ 只声明、不实现，Blueprint 里会出现一个可以接逻辑的 Event 节点。
	 * 这是“C++ 写底层、Blueprint 写表现”的典型接口。
	 */
	UFUNCTION(BlueprintImplementableEvent, Category = "McpLab")
	void OnLanternToggled(bool bIsOn);

	virtual void BeginPlay() override;
	virtual void SetupPlayerInputComponent(UInputComponent* PlayerInputComponent) override;

#if WITH_EDITOR
	/** 编辑器里属性被改动后调用（Details 面板、MCP SetProperties 都会触发）。第 2 课 Part 3b：让改动在 PIE 中立即生效。 */
	virtual void PostEditChangeProperty(FPropertyChangedEvent& PropertyChangedEvent) override;
#endif

private:
	/** 按 SpeedMultiplier 重新计算移动组件的 MaxSpeed，并打日志。 */
	void ApplySpeedMultiplier(const TCHAR* Reason);

	/** 倍率作用前的 MaxSpeed（BeginPlay 时记录）。普通成员即可：不需要反射、GC 或序列化。 */
	float BaseMaxSpeed = 0.0f;

	/** 组件用 TObjectPtr + UPROPERTY：GC 才知道 Pawn 引用着它。VisibleAnywhere = 只读显示。 */
	UPROPERTY(VisibleAnywhere, Category = "McpLab")
	TObjectPtr<UPointLightComponent> Lantern;

	/** 本次运行中开关了多少次。VisibleInstanceOnly + Transient：只在实例上显示、不保存。 */
	UPROPERTY(VisibleInstanceOnly, Transient, Category = "McpLab")
	int32 ToggleCount = 0;
};
