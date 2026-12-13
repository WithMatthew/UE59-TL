#include "McpLabGameMode.h"

#include "McpLabPawn.h"

AMcpLabGameMode::AMcpLabGameMode()
{
	// 父类构造函数先执行（设置为 ADefaultPawn），这里覆盖掉。
	// 想用 Blueprint 子类的话，在 Project Settings > Maps & Modes 或 World Settings 里覆盖即可，不用改 C++。
	DefaultPawnClass = AMcpLabPawn::StaticClass();
}
