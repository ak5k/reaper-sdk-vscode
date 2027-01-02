#include "my_plugin.h"

#include <memory>
#include <stdio.h>

#include <realtime_check.h>
#include <reaper_plugin_functions.h>
#include <reascript_vararg.h>

// Prefix of the exported functions: reaper.MYAPI_GetVersion() in Lua
#define API_ID         MYAPI
#define API_NAME(name) STRINGIZE(API_ID) "_" name

namespace PROJECT_NAME
{

// --- State ------------------------------------------------------------------

// Our mighty program state: all that the plug-in keeps between the calls from REAPER. Those should not use the heap, so
// keep strings, vectors and maps here, and reserve them in a constructor.
class State
{
public:
    int commandId{0};
    bool isActive{false};
};

// From Register() until Unregister(), or null while the plug-in is idle
static std::unique_ptr<State> state;

static const char ACTION_NAME[] = STRINGIZE(PROJECT_VENDOR) ": " STRINGIZE(PROJECT_NAME);
static custom_action_register_t action = {0, ACTION_ID, ACTION_NAME, nullptr};

REAPER_PLUGIN_HINSTANCE hInstance = nullptr;

// --- Business logic ---------------------------------------------------------

// Called on every timer tick when the action is active, or once per trigger.
static void MainFunctionOfMyPlugin() REALTIME_CHECKED
{
    ShowConsoleMsg("hello, world\n");
}

// --- REAPER action callbacks ------------------------------------------------

static void SetActive(bool isActive)
{
    if (isActive == state->isActive)
        return;
    state->isActive = isActive;
    plugin_register(isActive ? "timer" : "-timer", (void*)MainFunctionOfMyPlugin);
}

// Called when any action is triggered. Returns true if we handled it.
static bool
OnAction(KbdSectionInfo*, int command, int value, int /*value2*/, int /*relativeMode*/, HWND) REALTIME_CHECKED
{
    if (command != state->commandId)
        return false;

    // REAPER runs the action again with 0 when a MIDI button is released.
    if (value == 0)
        return true;

    if (RUN_ON_TIMER)
        SetActive(!state->isActive);
    else
        MainFunctionOfMyPlugin();
    return true;
}

// Called by REAPER to query the toggle state of an action.
// Returns 1 (active), 0 (inactive), or -1 (not our command, or no toggle).
static int GetToggleState(int command) REALTIME_CHECKED
{
    if (command != state->commandId || !RUN_ON_TIMER)
        return -1;
    return state->isActive ? 1 : 0;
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
) REALTIME_CHECKED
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
) REALTIME_CHECKED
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
    {                                      "toggleaction",                              (void*)GetToggleState},
    {                                      "hookcommand2",                                    (void*)OnAction},
    {      "API_" API_NAME("ReaScriptAPIFunctionExample"),                 (void*)ReaScriptAPIFunctionExample},
    {   "APIdef_" API_NAME("ReaScriptAPIFunctionExample"),                          (void*)EXAMPLE_DEFINITION},
    {"APIvararg_" API_NAME("ReaScriptAPIFunctionExample"), (void*)REASCRIPT_CALL(ReaScriptAPIFunctionExample)},
    {                       "API_" API_NAME("GetVersion"),                                  (void*)GetVersion},
    {                    "APIdef_" API_NAME("GetVersion"),                      (void*)GET_VERSION_DEFINITION},
    {                 "APIvararg_" API_NAME("GetVersion"),                  (void*)REASCRIPT_CALL(GetVersion)},
};

// Called on load.
void Register()
{
    state = std::make_unique<State>();
    state->commandId = plugin_register("custom_action", &action);
    if (state->commandId == 0)
    {
        state.reset();
        ShowConsoleMsg(STRINGIZE(PROJECT_NAME) " is not loaded: another copy of it is already loaded.\n");
        return;
    }

    for (const Registration& registration : REGISTRATIONS)
        plugin_register(registration.type, registration.pointer);
}

// Called on unload.
void Unregister()
{
    if (!state)
        return;

    SetActive(false);
    for (const Registration& registration : REGISTRATIONS)
    {
        char type[128] = "";
        snprintf(type, sizeof(type), "-%s", registration.type);
        plugin_register(type, registration.pointer);
    }
    plugin_register("-custom_action", &action);
    state.reset();
}

} // namespace PROJECT_NAME
