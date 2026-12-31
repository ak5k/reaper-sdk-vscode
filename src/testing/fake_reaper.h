#pragma once

#include <WDL/wdltypes.h>
//
#include <reaper_plugin.h>

#include <set>
#include <string>
#include <vector>

struct FakeRegistration
{
    std::string type;
    void* pointer;
    std::string idStr; // of an action
    int commandId;     // of an action, otherwise 0
};

// Models what the comments of the REAPER SDK say. Add the API functions that your plug-in uses to the list in
// fake_reaper.cpp. A call that breaks a rule of the SDK fails the test.
struct FakeReaper
{
    std::string console;
    std::set<std::string> missingFunctions; // that this version of REAPER doesn't have
    std::vector<FakeRegistration> registrations;
    int nextCommandId = 50000;
};

extern FakeReaper fakeReaper;

void ResetFakeReaper();

extern "C" REAPER_PLUGIN_DLL_EXPORT int REAPER_PLUGIN_ENTRYPOINT(REAPER_PLUGIN_HINSTANCE, reaper_plugin_info_t* rec);

// Call the entry point as REAPER does.
int LoadFakePlugin();
void UnloadFakePlugin();
std::vector<std::string> GetFakeFunctionNames();

// What the plug-in registered under this name, or null
void* FindFakeRegistration(const char* type);

// The command of the action with this idStr, or 0
int FindFakeAction(const char* idStr);

// What the user does
bool RunFakeAction(int command, int value); // returns whether the plug-in handled it
void RunFakeTimers();
