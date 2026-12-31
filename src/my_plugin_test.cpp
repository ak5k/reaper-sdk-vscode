#include "my_plugin.h"
#include "testing/fake_reaper.h"

#include <gtest/gtest.h>

typedef void (*GetVersionFunction)(int*, int*, int*, int*, char*, int, char*, int);
typedef int (*ExampleFunction)(int, bool, double, const char*, int, const int*, double*, char*, int);
typedef const void* (*VarargFunction)(void** arguments, int count);

class MyPluginTest : public testing::Test
{
protected:
    int command = 0;

    void SetUp() override
    {
        ResetFakeReaper();
        ASSERT_EQ(LoadFakePlugin(), 1);
        command = FindFakeAction(ACTION_ID);
        ASSERT_NE(command, 0);
    }

    void TearDown() override
    {
        UnloadFakePlugin();
    }
};

TEST_F(MyPluginTest, ActionTurnsTheTimerOnAndOff)
{
    if (!PROJECT_NAME::RUN_ON_TIMER)
        GTEST_SKIP();
    typedef int (*ToggleFunction)(int);
    ToggleFunction getToggleState = (ToggleFunction)FindFakeRegistration("toggleaction");
    ASSERT_NE(getToggleState, nullptr);
    EXPECT_EQ(getToggleState(command), 0);
    EXPECT_EQ(getToggleState(command + 1), -1);

    EXPECT_TRUE(RunFakeAction(command, 63));
    EXPECT_EQ(getToggleState(command), 1);
    RunFakeTimers();
    EXPECT_EQ(fakeReaper.console, "hello, world\n");

    EXPECT_TRUE(RunFakeAction(command, 63));
    EXPECT_EQ(getToggleState(command), 0);
    RunFakeTimers();
    EXPECT_EQ(fakeReaper.console, "hello, world\n");
}

TEST_F(MyPluginTest, ReleasedMidiButtonDoesNotRunTheActionAgain)
{
    EXPECT_TRUE(RunFakeAction(command, 127));
    EXPECT_TRUE(RunFakeAction(command, 0));
    RunFakeTimers();
    EXPECT_EQ(fakeReaper.console, "hello, world\n");
}

TEST_F(MyPluginTest, OtherActionsAreNotHandled)
{
    EXPECT_FALSE(RunFakeAction(command + 1, 63));
}

TEST_F(MyPluginTest, GetVersionReturnsTheVersionFromCmake)
{
    GetVersionFunction getVersion = (GetVersionFunction)FindFakeRegistration("API_MYAPI_GetVersion");
    ASSERT_NE(getVersion, nullptr);
    int major = -1;
    int minor = -1;
    int patch = -1;
    int tweak = -1;
    char commit[64] = "";
    char branch[256] = "";
    getVersion(&major, &minor, &patch, &tweak, commit, sizeof(commit), branch, sizeof(branch));

    EXPECT_EQ(major, PROJECT_VERSION_MAJOR);
    EXPECT_EQ(minor, PROJECT_VERSION_MINOR);
    EXPECT_EQ(patch, PROJECT_VERSION_PATCH);
    EXPECT_EQ(tweak, PROJECT_VERSION_TWEAK);
    EXPECT_STREQ(commit, PROJECT_VERSION_COMMIT);
    EXPECT_STREQ(branch, PROJECT_VERSION_BRANCH);
}

TEST_F(MyPluginTest, GetVersionStaysInsideTheBuffers)
{
    GetVersionFunction getVersion = (GetVersionFunction)FindFakeRegistration("API_MYAPI_GetVersion");
    ASSERT_NE(getVersion, nullptr);
    int number = 0;
    char commit[] = "abcdef";
    char branch[] = "abcdef";
    getVersion(&number, &number, &number, &number, commit + 1, 0, branch, 3);
    EXPECT_STREQ(commit, "abcdef");
    EXPECT_EQ(branch[2], 0);
    EXPECT_EQ(branch[3], 'd');
}

TEST_F(MyPluginTest, ExampleReturnsTheSquareAndTheSum)
{
    ExampleFunction example = (ExampleFunction)FindFakeRegistration("API_MYAPI_ReaScriptAPIFunctionExample");
    ASSERT_NE(example, nullptr);
    int addend = 4;
    double sum = 0.;
    char copy[8] = "";
    EXPECT_EQ(example(3, false, 0.5, "text", 4, &addend, &sum, copy, sizeof(copy)), 9);
    EXPECT_EQ(sum, 7.5);
    EXPECT_STREQ(copy, "");
    EXPECT_EQ(example(3, false, 0.5, "text", 4, &addend, nullptr, nullptr, 0), 9);
}

TEST_F(MyPluginTest, ExampleTerminatesTheCopiedText)
{
    ExampleFunction example = (ExampleFunction)FindFakeRegistration("API_MYAPI_ReaScriptAPIFunctionExample");
    ASSERT_NE(example, nullptr);
    char copy[] = "xxxxxxxx";
    example(1, true, 0., "text", 4, nullptr, nullptr, copy, sizeof(copy));
    EXPECT_STREQ(copy, "text");
    example(1, true, 0., "text", 4, nullptr, nullptr, copy, 3);
    EXPECT_STREQ(copy, "te");
}

TEST_F(MyPluginTest, ReaScriptCallsTheExampleWithAnArrayOfArguments)
{
    VarargFunction example = (VarargFunction)FindFakeRegistration("APIvararg_MYAPI_ReaScriptAPIFunctionExample");
    ASSERT_NE(example, nullptr);
    double decimalNumber = 0.5;
    int addend = 4;
    double sum = 0.;
    char copy[8] = "";
    // REAPER passes the numbers in pointers.
    // NOLINTBEGIN(performance-no-int-to-ptr)
    void* arguments[] = {
        (void*)(intptr_t)3,
        (void*)(intptr_t)1,
        &decimalNumber,
        (void*)"text",
        (void*)(intptr_t)4,
        &addend,
        &sum,
        copy,
        (void*)(intptr_t)sizeof(copy),
    };
    // NOLINTEND(performance-no-int-to-ptr)
    EXPECT_EQ((intptr_t)example(arguments, 9), 9);
    EXPECT_EQ(sum, 7.5);
    EXPECT_STREQ(copy, "text");
}
