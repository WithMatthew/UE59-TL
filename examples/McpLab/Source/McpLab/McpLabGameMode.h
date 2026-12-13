#pragma once

#include "CoreMinimal.h"
#include "GameFramework/GameModeBase.h"
#include "McpLabGameMode.generated.h"

/**
 * 第 2 课的 GameMode：规则层。这里只做一件事：让玩家生成 AMcpLabPawn，而不是引擎默认的 ADefaultPawn。
 * 对照 Engine/Source/Runtime/Engine/Private/GameModeBase.cpp:72（父类构造函数里设置 DefaultPawnClass = ADefaultPawn）。
 */
UCLASS()
class MCPLAB_API AMcpLabGameMode : public AGameModeBase
{
	GENERATED_BODY()

public:
	AMcpLabGameMode();
};
