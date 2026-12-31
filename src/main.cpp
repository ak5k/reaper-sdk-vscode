#include "my_plugin.h"

#include <stdio.h>

#define REAPERAPI_IMPLEMENT
#include <reaper_plugin_functions.h>

#define REQUIRED_API(name) {(void**)&(name), #name}

struct ApiImport
{
    void** pointer;
    const char* name;
};

static void ReportMissingFunction(const char* name)
{
    char message[256] = "";
    snprintf(
        message,
        sizeof(message),
        "%s is not loaded: this version of REAPER doesn't have the API function \"%s\".\n",
        STRINGIZE(PROJECT_NAME), name
        );
    if (ShowConsoleMsg)
        ShowConsoleMsg(message);
    else
        fputs(message, stderr);
}

static bool LoadApi(void* (*getFunction)(const char*))
{
    if (!getFunction)
        return false;

    // Add every REAPER API function that you use. tools/reaperapi-funcs.sh reports the ones that are missing here.
    const ApiImport imports[] = {
        REQUIRED_API(ShowConsoleMsg), // first, so that it can report the others
        REQUIRED_API(plugin_register),
    };

    for (const ApiImport& import : imports)
    {
        *import.pointer = getFunction(import.name);
        if (!*import.pointer)
        {
            ReportMissingFunction(import.name);
            return false;
        }
    }
    return true;
}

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
    if (rec->caller_version == REAPER_PLUGIN_VERSION && LoadApi(rec->GetFunc))
    {
        PROJECT_NAME::hInstance = instance;
        PROJECT_NAME::Register();
    }
    return 1;
}
}
