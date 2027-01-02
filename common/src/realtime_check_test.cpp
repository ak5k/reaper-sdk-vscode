#include "realtime_check.h"
#include "reascript_vararg.h"

#include <gtest/gtest.h>

#include <mutex>
#include <string>
#include <vector>

static const char* const LONG_TEXT = "a text that is too long to be stored in the string itself";

static int CopyText()
{
    std::string text = LONG_TEXT;
    text += LONG_TEXT;
    return (int)text.size();
}

static int ReuseText(std::string* text) REALTIME_CHECKED
{
    *text = LONG_TEXT;
    *text += LONG_TEXT;
    return (int)text->size();
}

static int ReuseNumbers(std::vector<int>* numbers, int count) REALTIME_CHECKED
{
    numbers->clear();
    for (int i = 0; i < count; i++)
    {
        numbers->push_back(i);
    }
    return (int)numbers->size();
}

TEST(RealtimeCheck, ReservedContainersPass)
{
    std::string text;
    text.reserve(1000);
    EXPECT_EQ(CopyText(), ReuseText(&text));
    std::vector<int> numbers;
    numbers.reserve(1000);
    EXPECT_EQ(1000, ReuseNumbers(&numbers, 1000));
}

static int Subtract(int left, int right) REALTIME_CHECKED
{
    return left - right;
}

TEST(RealtimeCheck, ScriptsCanCallCheckedFunctions)
{
    void* arguments[] = {(void*)(intptr_t)2, (void*)(intptr_t)5};
    EXPECT_EQ((void*)(intptr_t)-3, REASCRIPT_CALL(Subtract)(arguments, 2));
}

static int CopyTextWhereAllowed() REALTIME_CHECKED
{
    ALLOW_BLOCKING_HERE();
    return CopyText();
}

TEST(RealtimeCheck, ExceptionsAreAllowed)
{
    EXPECT_EQ(CopyText(), CopyTextWhereAllowed());
}

static int CallFake() REALTIME_CHECKED
{
    return WITHOUT_CHECK(CopyText)();
}

TEST(RealtimeCheck, FakesMayAllocate)
{
    EXPECT_EQ(CopyText(), CallFake());
}

#ifdef HAS_REALTIME_CHECK

static int MakeTemporary() REALTIME_CHECKED
{
    return CopyText();
}

static void LockMutex() REALTIME_CHECKED
{
    static std::mutex mutex;
    std::lock_guard<std::mutex> lock(mutex);
}

// RTSan ends the process at an alarm.
TEST(RealtimeCheck, TemporariesAlarm)
{
    EXPECT_DEATH(MakeTemporary(), "unsafe function `malloc`");
}

TEST(RealtimeCheck, ContainersThatAreTooSmallAlarm)
{
    std::vector<int> numbers;
    numbers.reserve(10);
    EXPECT_DEATH(ReuseNumbers(&numbers, 11), "unsafe function `malloc`");
}

TEST(RealtimeCheck, LocksAlarm)
{
    EXPECT_DEATH(LockMutex(), "unsafe function `pthread_mutex_lock`");
}

#endif
