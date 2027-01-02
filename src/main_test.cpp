#include "my_plugin.h"
#include "testing/fake_reaper.h"

#include <gtest/gtest.h>

TEST(PluginEntryTest, LoadRegistersTheActionAndTheApi)
{
    ResetFakeReaper();
    EXPECT_EQ(LoadFakePlugin(), 1);
    EXPECT_NE(FindFakeRegistration("hookcommand2"), nullptr);
    EXPECT_NE(FindFakeRegistration("API_MYAPI_GetVersion"), nullptr);
    EXPECT_EQ(fakeHost.console, "");
    UnloadFakePlugin();
}

TEST(PluginEntryTest, UnloadUnregistersEverything)
{
    ResetFakeReaper();
    ASSERT_EQ(LoadFakePlugin(), 1);
    ASSERT_TRUE(RunFakeAction(FindFakeAction(ACTION_ID), 63)); // starts the timer
    UnloadFakePlugin();
    for (const FakeRegistration& registration : fakeHost.registrations)
        ADD_FAILURE() << registration.type << " " << registration.idStr << " is still registered.";
}

TEST(PluginEntryTest, LoadNamesTheFunctionThatReaperLacks)
{
    for (const std::string& name : GetFakeFunctionNames())
    {
        SCOPED_TRACE(name);
        ResetFakeReaper();
        fakeHost.missingFunctions.insert(name);
        EXPECT_EQ(LoadFakePlugin(), 1); // idle
        EXPECT_TRUE(fakeHost.registrations.empty());
        UnloadFakePlugin();
        if (name == "ShowConsoleMsg") // which reports the others
            continue;
        EXPECT_NE(fakeHost.console.find("\"" + name + "\""), std::string::npos) << fakeHost.console;
    }
}

TEST(PluginEntryTest, SecondCopyOfThePluginStaysIdleAndSaysSo)
{
    ResetFakeReaper();
    fakeHost.registrations.push_back({"custom_action", nullptr, ACTION_ID, "", 40000});
    EXPECT_EQ(LoadFakePlugin(), 1);
    EXPECT_EQ(fakeHost.registrations.size(), 1u);
    EXPECT_NE(fakeHost.console.find(STRINGIZE(PROJECT_NAME)), std::string::npos) << fakeHost.console;
    UnloadFakePlugin();
    EXPECT_EQ(fakeHost.registrations.size(), 1u);
}
