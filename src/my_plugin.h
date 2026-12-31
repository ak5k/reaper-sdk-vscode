#pragma once

#include "config.h"

#include <WDL/wdltypes.h>
//
#include <reaper_plugin.h>

#define STRINGIZE_ARGUMENT(x) #x
#define STRINGIZE(x)          STRINGIZE_ARGUMENT(x)

namespace PROJECT_NAME
{

extern REAPER_PLUGIN_HINSTANCE hInstance; // used for dialogs, if any

void Register();
void Unregister();

} // namespace PROJECT_NAME
