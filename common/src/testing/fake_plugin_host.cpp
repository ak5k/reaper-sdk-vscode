#include "fake_plugin_host.h"

#include <gtest/gtest.h>
#include <string.h>

FakeHost fakeHost;

static void FakeShowConsoleMsg(const char* message)
{
    if (message[0] == 0) // an empty text clears the console
    {
        fakeHost.console.clear();
    }
    fakeHost.console += message;
}

static int FakePluginRegister(const char* name, void* pointer)
{
    bool isUnregistering = name[0] == '-';
    // < only puts it before others of its type.
    const char* type = isUnregistering || name[0] == '<' ? name + 1 : name;
    FakeRegistration registration = {type, pointer, "", "", 0};
    if (registration.type == "custom_action")
    {
        custom_action_register_t* action = (custom_action_register_t*)pointer;
        registration = {type, nullptr, action->idStr, action->name ? action->name : "", 0};
    }

    std::vector<FakeRegistration>& registrations = fakeHost.registrations;
    int index = 0;
    while (index < (int)registrations.size()
           && (registrations[index].type != registration.type
               || registrations[index].pointer != registration.pointer
               || registrations[index].idStr != registration.idStr))
    {
        index++;
    }
    bool isRegistered = index < (int)registrations.size();

    if (isUnregistering)
    {
        if (!isRegistered)
        {
            ADD_FAILURE() << "There is nothing registered for " << type << " " << registration.idStr;
            return 0;
        }
        registrations.erase(registrations.begin() + index);
        return 1;
    }

    if (isRegistered)
    {
        if (registration.type != "custom_action") // another copy of the extension may have the same action
        {
            ADD_FAILURE() << type << " is already registered.";
        }
        return 0;
    }
    if (registration.type == "custom_action")
    {
        registration.commandId = fakeHost.nextCommandId++;
    }
    registrations.push_back(registration);
    return registration.commandId ? registration.commandId : 1;
}

void ResetFakeHost(const std::vector<FakeFunction>& functions)
{
    fakeHost = FakeHost();
    fakeHost.functions = functions;
}

std::vector<std::string> GetFakeFunctionNames()
{
    std::vector<std::string> names = {"ShowConsoleMsg", "plugin_register"};
    for (const FakeFunction& function : fakeHost.functions)
    {
        names.push_back(function.name);
    }
    return names;
}

int LoadFakePlugin()
{
    reaper_plugin_info_t info =
        {REAPER_PLUGIN_VERSION, nullptr, WITHOUT_CHECK(FakePluginRegister), WITHOUT_CHECK(GetFakeFunction)};
    return REAPER_PLUGIN_ENTRYPOINT(nullptr, &info);
}

void UnloadFakePlugin()
{
    REAPER_PLUGIN_ENTRYPOINT(nullptr, nullptr);
}

void* GetFakeFunction(const char* name)
{
    fakeHost.requestedFunctions.push_back(name);
    if (fakeHost.missingFunctions.count(name))
    {
        return nullptr;
    }
    if (strcmp(name, "ShowConsoleMsg") == 0)
    {
        return (void*)WITHOUT_CHECK(FakeShowConsoleMsg);
    }
    if (strcmp(name, "plugin_register") == 0)
    {
        return (void*)WITHOUT_CHECK(FakePluginRegister);
    }
    for (const FakeFunction& function : fakeHost.functions)
    {
        if (strcmp(function.name, name) == 0)
        {
            return function.pointer;
        }
    }
    void* exported = FindFakeRegistration((std::string("API_") + name).c_str());
    return exported ? exported : fakeHost.otherFunction;
}

void* FindFakeRegistration(const char* type)
{
    for (const FakeRegistration& registration : fakeHost.registrations)
    {
        if (registration.type == type)
        {
            return registration.pointer;
        }
    }
    return nullptr;
}

int CountFakeRegistrations(const char* type)
{
    int count = 0;
    for (const FakeRegistration& registration : fakeHost.registrations)
    {
        if (registration.type == type)
        {
            count++;
        }
    }
    return count;
}

int FindFakeAction(const char* idStr)
{
    for (const FakeRegistration& registration : fakeHost.registrations)
    {
        if (registration.type == "custom_action" && registration.idStr == idStr)
        {
            return registration.commandId;
        }
    }
    return 0;
}

bool RunFakeAction(int command, int value, int relativeMode)
{
    typedef bool (*Hook)(KbdSectionInfo*, int, int, int, int, HWND);
    std::vector<FakeRegistration> registrations = fakeHost.registrations; // a hook may change them
    for (const FakeRegistration& registration : registrations)
    {
        if (registration.type == "hookcommand2"
            && ((Hook)registration.pointer)(nullptr, command, value, -1, relativeMode, nullptr))
        {
            return true;
        }
    }
    return false;
}

void RunFakeTimers()
{
    std::vector<FakeRegistration> registrations = fakeHost.registrations; // a timer may remove itself
    for (const FakeRegistration& registration : registrations)
    {
        if (registration.type == "timer")
        {
            ((void (*)())registration.pointer)();
        }
    }
}
