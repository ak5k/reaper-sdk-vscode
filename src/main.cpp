#include "my_plugin.h"

#include <stdio.h>

// The build generates this list of the REAPER API functions that the sources use.
#include "reaper_api_wants.h"
#define REAPERAPI_MINIMAL
#define REAPERAPI_IMPLEMENT
#include <reaper_plugin_functions.h>

// Globals, since REAPERAPI_LoadAPI passes only a name to its callback and returns only the number of failures.
static void* (*getReaperFunction)(const char*) = nullptr;
static const char* missingFunction = nullptr;

static void* ImportFunction(const char* name)
{
    void* function = getReaperFunction(name);
    if (!function && !missingFunction)
        missingFunction = name;
    return function;
}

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

    getReaperFunction = getFunction;
    missingFunction = nullptr;
    if (REAPERAPI_LoadAPI(ImportFunction) != 0)
    {
        ReportMissingFunction(missingFunction);
        return false;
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
