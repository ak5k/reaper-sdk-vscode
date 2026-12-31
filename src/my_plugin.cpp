#include "my_plugin.h"

#include <stdio.h>

#include <reaper_plugin_functions.h>
#include <reascript_vararg.hpp>

// Prefix of the exported functions: reaper.MYAPI_GetVersion() in Lua
#define API_ID         MYAPI
#define API_NAME(name) STRINGIZE(API_ID) "_" name

namespace PROJECT_NAME
{

// --- State ------------------------------------------------------------------

// Our mighty program state
struct ActionState
{
    int commandId; // 0 while the plug-in is idle
    bool isActive;
};

static ActionState actionState = {0, false};

static custom_action_register_t action = {
    0,
    STRINGIZE(PROJECT_VENDOR) "_" STRINGIZE(PROJECT_NAME) "_COMMAND",
    STRINGIZE(PROJECT_VENDOR) ": " STRINGIZE(PROJECT_NAME),
    nullptr,
};

REAPER_PLUGIN_HINSTANCE hInstance = nullptr;

// --- Business logic ---------------------------------------------------------

// Build-time switch: run business logic on every REAPER timer tick (true),
// or execute once per action trigger (false).
static const bool RUN_ON_TIMER = true;

// Called on every timer tick when the action is active, or once per trigger.
static void MainFunctionOfMyPlugin()
{
    ShowConsoleMsg("hello, world\n");
}

// --- REAPER action callbacks ------------------------------------------------

static void SetActive(bool isActive)
{
    if (isActive == actionState.isActive)
        return;
    actionState.isActive = isActive;
    plugin_register(isActive ? "timer" : "-timer", (void*)MainFunctionOfMyPlugin);
}

// Called when any action is triggered. Returns true if we handled it.
static bool OnAction(KbdSectionInfo* section, int command, int value, int value2, int relativeMode, HWND window)
{
    if (command != actionState.commandId)
        return false;

    // REAPER runs the action again with 0 when a MIDI button is released.
    if (value == 0)
        return true;

    if (RUN_ON_TIMER)
        SetActive(!actionState.isActive);
    else
        MainFunctionOfMyPlugin();
    return true;
}

// Called by REAPER to query the toggle state of an action.
// Returns 1 (active), 0 (inactive), or -1 (not our command, or no toggle).
static int GetToggleState(int command)
{
    if (command != actionState.commandId || !RUN_ON_TIMER)
        return -1;
    return actionState.isActive ? 1 : 0;
}

// --- Exported ReaScript API functions ---------------------------------------

// An API function needs a definition for ReaScript: its return type, parameter types, parameter names and help text,
// each ending in a zero. REAPER recognizes the endings of the names: Out, InOptional, OutOptional, and _sz for the size
// of the text buffer before it. ReaScript takes a number for an int* that is InOptional, but not for a const int*.

static const char EXAMPLE_DEFINITION[] =
    "int\0"
    "int,bool,double,const char*,int,int*,double*,char*,int\0"
    "wholeNumber,copyText,decimalNumber,text,text_sz,addendInOptional,sumOutOptional,copyOutOptional,"
    "copyOutOptional_sz\0"
    "Returns the square of wholeNumber.\n"
    "With addend, sum is the sum of all numbers. With copyText, copy is a copy of the text.\n";

static int ReaScriptAPIFunctionExample(
    int wholeNumber,
    bool copyText,
    double decimalNumber,
    const char* text,
    int textSize,
    const int* addendInOptional,
    double* sumOutOptional,
    char* copyOutOptional,
    int copySize
)
{
    if (addendInOptional && sumOutOptional)
        *sumOutOptional = *addendInOptional + wholeNumber + decimalNumber;

    if (copyText && copyOutOptional)
        snprintf(copyOutOptional, copySize, "%.*s", textSize, text);

    return wholeNumber * wholeNumber;
}

static const char GET_VERSION_DEFINITION[] =
    "void\0"
    "int*,int*,int*,int*,char*,int,char*,int\0"
    "majorOut,minorOut,patchOut,tweakOut,commitOut,commitOut_sz,branchOut,branchOut_sz\0"
    "Returns version numbers of this plugin.\n";

static void GetVersion(
    int* majorOut,
    int* minorOut,
    int* patchOut,
    int* tweakOut,
    char* commitOut,
    int commitSize,
    char* branchOut,
    int branchSize
)
{
    *majorOut = PROJECT_VERSION_MAJOR;
    *minorOut = PROJECT_VERSION_MINOR;
    *patchOut = PROJECT_VERSION_PATCH;
    *tweakOut = PROJECT_VERSION_TWEAK;
    snprintf(commitOut, commitSize, "%s", PROJECT_VERSION_COMMIT);
    snprintf(branchOut, branchSize, "%s", PROJECT_VERSION_BRANCH);
}

// --- Plugin lifecycle -------------------------------------------------------

struct Registration
{
    const char* type;
    void* pointer;
};

// API_ is for other plug-ins, APIvararg_ for ReaScript, and APIdef_ describes the function.
static const Registration REGISTRATIONS[] = {
    {                                      "toggleaction",                                    (void*)GetToggleState},
    {                                      "hookcommand2",                                          (void*)OnAction},
    {      "API_" API_NAME("ReaScriptAPIFunctionExample"),                       (void*)ReaScriptAPIFunctionExample},
    {   "APIdef_" API_NAME("ReaScriptAPIFunctionExample"),                                (void*)EXAMPLE_DEFINITION},
    {"APIvararg_" API_NAME("ReaScriptAPIFunctionExample"), (void*)&InvokeReaScriptAPI<&ReaScriptAPIFunctionExample>},
    {                       "API_" API_NAME("GetVersion"),                                        (void*)GetVersion},
    {                    "APIdef_" API_NAME("GetVersion"),                            (void*)GET_VERSION_DEFINITION},
    {                 "APIvararg_" API_NAME("GetVersion"),                  (void*)&InvokeReaScriptAPI<&GetVersion>},
};

// Called on load.
void Register()
{
    actionState.commandId = plugin_register("custom_action", &action);
    if (actionState.commandId == 0)
    {
        ShowConsoleMsg(STRINGIZE(PROJECT_NAME) " is not loaded: another copy of it is already loaded.\n");
        return;
    }

    for (const Registration& registration : REGISTRATIONS)
        plugin_register(registration.type, registration.pointer);
}

// Called on unload.
void Unregister()
{
    if (actionState.commandId == 0)
        return;

    SetActive(false);
    for (const Registration& registration : REGISTRATIONS)
    {
        char type[128] = "";
        snprintf(type, sizeof(type), "-%s", registration.type);
        plugin_register(type, registration.pointer);
    }
    plugin_register("-custom_action", &action);
    actionState.commandId = 0;
}

} // namespace PROJECT_NAME
