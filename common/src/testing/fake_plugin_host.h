#pragma once

#include <WDL/wdltypes.h>
//
#include <reaper_plugin.h>

#include "../realtime_check.h"

#include <set>
#include <string>
#include <vector>

// The part of a fake REAPER that all extensions need: it loads the extension through its entry point, as REAPER does,
// and keeps what that registers. The extension adds fakes of the API functions that it uses. Models what the comments
// of the REAPER SDK say, and a call that breaks a rule of them fails the test.

struct FakeFunction
{
    const char* name;
    void* pointer;
};

// An entry for FakeGetTrack() in a list of them. Include reaper_plugin_functions.h: the cast checks the signature.
// RTSan checks the extension and not the fake. So write an entry without this for a fake that calls the
// extension back, which would go unchecked, too.
#define FAKE(name) {#name, (void*)static_cast<decltype(name)>(WITHOUT_CHECK(Fake##name))}

struct FakeRegistration
{
    std::string type;
    void* pointer;
    std::string idStr; // of an action
    std::string name;  // of an action
    int commandId;     // of an action, otherwise 0
};

struct FakeHost
{
    std::string console;
    std::vector<FakeFunction> functions;         // besides ShowConsoleMsg and plugin_register
    void* otherFunction = nullptr;               // what the extension gets for a function without a fake
    std::set<std::string> missingFunctions;      // that this version of REAPER doesn't have
    std::vector<std::string> requestedFunctions; // by the extension
    std::vector<FakeRegistration> registrations;
    int nextCommandId = 50000;
};

extern FakeHost fakeHost;

void ResetFakeHost(const std::vector<FakeFunction>& functions);
std::vector<std::string> GetFakeFunctionNames(); // with the two that are always there

extern "C" REAPER_PLUGIN_DLL_EXPORT int REAPER_PLUGIN_ENTRYPOINT(REAPER_PLUGIN_HINSTANCE, reaper_plugin_info_t* rec);

// Call the entry point as REAPER does.
int LoadFakePlugin();
void UnloadFakePlugin();

// As GetFunc of reaper_plugin_info_t. Also finds the functions that the extension exports.
void* GetFakeFunction(const char* name);

// What the extension registered under this name, or null
void* FindFakeRegistration(const char* type);
int CountFakeRegistrations(const char* type);

// The command of the action with this idStr, or 0
int FindFakeAction(const char* idStr);

// What the user does. Returns whether the extension handled it.
bool RunFakeAction(int command, int value, int relativeMode = 0);

void RunFakeTimers();
