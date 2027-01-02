#pragma once

#include "config.h"

#include <WDL/wdltypes.h>
//
#include <reaper_plugin.h>
#include <realtime_check.h>

#define STRINGIZE_ARGUMENT(x) #x
#define STRINGIZE(x)          STRINGIZE_ARGUMENT(x)

#define ACTION_ID STRINGIZE(PROJECT_VENDOR) "_" STRINGIZE(PROJECT_NAME) "_COMMAND"

namespace PROJECT_NAME
{

extern REAPER_PLUGIN_HINSTANCE hInstance; // used for dialogs, if any

void Register();
void Unregister();

// Build-time switch: run business logic on every REAPER timer tick (true),
// or execute once per action trigger (false).
static const bool RUN_ON_TIMER = true;

// Exported to ReaScript, see my_plugin.cpp
int ReaScriptAPIFunctionExample(
    int wholeNumber,
    bool copyText,
    double decimalNumber,
    const char* text,
    int textSize,
    const int* addendInOptional,
    double* sumOutOptional,
    char* copyOutOptional,
    int copySize
) REALTIME_CHECKED;

} // namespace PROJECT_NAME
