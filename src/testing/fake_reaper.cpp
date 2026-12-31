#include "fake_reaper.h"

#include <string.h>

#include <gtest/gtest.h>
#include <reaper_plugin_functions.h>

FakeReaper fakeReaper;

static void FakeShowConsoleMsg(const char* message)
{
    if (message[0] == 0) // an empty text clears the console
        fakeReaper.console.clear();
    fakeReaper.console += message;
}

static int Fakeplugin_register(const char* name, void* pointer)
{
    bool isUnregistering = name[0] == '-';
    const char* type = isUnregistering ? name + 1 : name;
    FakeRegistration registration = {type, pointer, "", 0};
    if (registration.type == "custom_action")
    {
        custom_action_register_t* action = (custom_action_register_t*)pointer;
        registration.pointer = nullptr;
        registration.idStr = action->idStr;
    }

    std::vector<FakeRegistration>& registrations = fakeReaper.registrations;
    int index = 0;
    while (index < (int)registrations.size()
           && (registrations[index].type != registration.type
               || registrations[index].pointer != registration.pointer
               || registrations[index].idStr != registration.idStr))
        index++;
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
        if (registration.type != "custom_action") // another copy of the plug-in may have the same action
            ADD_FAILURE() << type << " is already registered.";
        return 0;
    }
    if (registration.type == "custom_action")
        registration.commandId = fakeReaper.nextCommandId++;
    registrations.push_back(registration);
    return registration.commandId ? registration.commandId : 1;
}

struct FakeFunction
{
    const char* name;
    void* pointer;
};

#define FAKE(name) {#name, (void*)Fake##name}

static const FakeFunction FAKE_FUNCTIONS[] = {
    FAKE(ShowConsoleMsg),
    FAKE(plugin_register),
};

static void* GetFakeFunction(const char* name)
{
    if (fakeReaper.missingFunctions.count(name))
        return nullptr;
    for (const FakeFunction& function : FAKE_FUNCTIONS)
        if (strcmp(function.name, name) == 0)
            return function.pointer;
    return FindFakeRegistration((std::string("API_") + name).c_str());
}

void ResetFakeReaper()
{
    fakeReaper = FakeReaper();
}

int LoadFakePlugin()
{
    reaper_plugin_info_t info = {REAPER_PLUGIN_VERSION, nullptr, Fakeplugin_register, GetFakeFunction};
    return REAPER_PLUGIN_ENTRYPOINT(nullptr, &info);
}

void UnloadFakePlugin()
{
    REAPER_PLUGIN_ENTRYPOINT(nullptr, nullptr);
}

std::vector<std::string> GetFakeFunctionNames()
{
    std::vector<std::string> names;
    for (const FakeFunction& function : FAKE_FUNCTIONS)
        names.push_back(function.name);
    return names;
}

void* FindFakeRegistration(const char* type)
{
    for (const FakeRegistration& registration : fakeReaper.registrations)
        if (registration.type == type)
            return registration.pointer;
    return nullptr;
}

int FindFakeAction(const char* idStr)
{
    for (const FakeRegistration& registration : fakeReaper.registrations)
        if (registration.type == "custom_action" && registration.idStr == idStr)
            return registration.commandId;
    return 0;
}

bool RunFakeAction(int command, int value)
{
    typedef bool (*Hook)(KbdSectionInfo*, int, int, int, int, HWND);
    Hook hook = (Hook)FindFakeRegistration("hookcommand2");
    return hook && hook(nullptr, command, value, -1, 0, nullptr);
}

void RunFakeTimers()
{
    std::vector<FakeRegistration> registrations = fakeReaper.registrations; // a timer may remove itself
    for (const FakeRegistration& registration : registrations)
        if (registration.type == "timer")
            ((void (*)())registration.pointer)();
}
