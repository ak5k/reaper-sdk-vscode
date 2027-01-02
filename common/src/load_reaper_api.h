#pragma once

// Include this only in main.cpp, before the headers of the extension: it defines the REAPER API functions that the
// sources use. The build finds them, and lists them in reaper_api_wants.h.

#include <WDL/wdltypes.h>

#include "reaper_api_wants.h"
#define REAPERAPI_MINIMAL
#define REAPERAPI_IMPLEMENT
#include <reaper_plugin_functions.h>

#include <initializer_list>
#include <stdio.h>
#include <string.h>

// Tells the user why the extension stays idle, such as "it needs REAPER 7 or later".
static void ReportLoadFailure(const char* extensionName, const char* reason)
{
    char message[512] = "";
    snprintf(message, sizeof(message), "%s is not loaded: %s.\n", extensionName, reason);
    if (ShowConsoleMsg)
    {
        ShowConsoleMsg(message);
    }
    else
    {
        fputs(message, stderr);
    }
}

// Globals, since REAPERAPI_LoadAPI passes only a name to its callback and returns only the number of failures.
static void* (*getReaperFunction)(const char*) = nullptr;
static const std::initializer_list<const char*>* optionalReaperFunctions = nullptr; // during the call
static const char* missingReaperFunction = nullptr;

static void* ImportReaperFunction(const char* name)
{
    void* function = getReaperFunction(name);
    if (function || missingReaperFunction)
    {
        return function;
    }
    for (const char* optional : *optionalReaperFunctions)
    {
        if (strcmp(name, optional) == 0)
        {
            return nullptr;
        }
    }
    missingReaperFunction = name;
    return nullptr;
}

// Loads the functions. Reports the first one that this version of REAPER lacks, and returns false then. The optional
// ones can be null afterwards, so check them before each call.
static bool LoadReaperApi(
    const char* extensionName,
    void* (*getFunction)(const char*),
    std::initializer_list<const char*> optionalFunctions = {}
)
{
    if (!getFunction)
    {
        return false;
    }

    getReaperFunction = getFunction;
    optionalReaperFunctions = &optionalFunctions;
    missingReaperFunction = nullptr;
    REAPERAPI_LoadAPI(ImportReaperFunction); // its result also counts the optional ones
    optionalReaperFunctions = nullptr;
    if (missingReaperFunction)
    {
        char reason[256] = "";
        snprintf(
            reason,
            sizeof(reason),
            "this version of REAPER doesn't have the API function \"%s\"",
            missingReaperFunction
        );
        ReportLoadFailure(extensionName, reason);
        return false;
    }
    return true;
}
