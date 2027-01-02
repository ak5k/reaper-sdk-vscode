#include <load_reaper_api.h>

#include "my_plugin.h"

extern "C"
{
REAPER_PLUGIN_DLL_EXPORT int REAPER_PLUGIN_ENTRYPOINT(REAPER_PLUGIN_HINSTANCE instance, reaper_plugin_info_t* rec)
{
    if (!rec)
    {
        PROJECT_NAME::Unregister();
        return 0;
    }

    // Stays loaded but idle when it can't start: REAPER 7.86 crashes on quit after an entry point returned 0.
    if (rec->caller_version == REAPER_PLUGIN_VERSION && LoadReaperApi(STRINGIZE(PROJECT_NAME), rec->GetFunc))
    {
        PROJECT_NAME::hInstance = instance;
        PROJECT_NAME::Register();
    }
    return 1;
}
}
