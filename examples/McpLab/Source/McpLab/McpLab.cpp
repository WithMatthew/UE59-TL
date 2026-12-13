#include "McpLab.h"
#include "Modules/ModuleManager.h"

// 声明这是项目的“主游戏模块”。FDefaultGameModuleImpl 是一个空实现（不需要自定义 StartupModule）。
// 第三个参数是项目名，必须与 .uproject 文件名一致。
IMPLEMENT_PRIMARY_GAME_MODULE(FDefaultGameModuleImpl, McpLab, "McpLab");

DEFINE_LOG_CATEGORY(LogMcpLab);
