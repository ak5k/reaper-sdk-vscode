#include "reascript_vararg.h"

#include <gtest/gtest.h>

#include <stdio.h>

static void* Int(int value)
{
    return (void*)(intptr_t)value; // NOLINT(performance-no-int-to-ptr): as REAPER passes it
}

static int Subtract(int left, int right)
{
    return left - right;
}

static bool IsNegative(int value)
{
    return value < 0;
}

static double Scale(double value, int factor, bool isInverted)
{
    return isInverted ? value / factor : value * factor;
}

static const char* SkipCharacters(const char* text, int count)
{
    return text ? text + count : nullptr;
}

static void Describe(int number, double value, const char* name, char* textOut, int textSize, bool* isDoneOut)
{
    snprintf(textOut, textSize, "%d %.2f %s", number, value, name);
    *isDoneOut = true;
}

static int callCount = 0;

static void CountCall()
{
    callCount++;
}

TEST(ReaScriptCall, IntegersKeepTheirOrderAndSign)
{
    void* arguments[] = {Int(-5), Int(3)};
    EXPECT_EQ(Int(-8), REASCRIPT_CALL(Subtract)(arguments, 2));
}

TEST(ReaScriptCall, BooleansAreZeroOrOne)
{
    void* negative[] = {Int(-5)};
    void* positive[] = {Int(5)};
    EXPECT_EQ(Int(1), REASCRIPT_CALL(IsNegative)(negative, 1));
    EXPECT_EQ(Int(0), REASCRIPT_CALL(IsNegative)(positive, 1));
}

TEST(ReaScriptCall, DoublesAreInMemory)
{
    double value = -1.5;
    double result = 0.;
    void* arguments[] = {&value, Int(4), Int(0), &result};
    EXPECT_EQ(&result, REASCRIPT_CALL(Scale)(arguments, 4));
    EXPECT_EQ(-6., result);
    arguments[2] = Int(1);
    EXPECT_EQ(&result, REASCRIPT_CALL(Scale)(arguments, 4));
    EXPECT_EQ(-0.375, result);
}

TEST(ReaScriptCall, PointersArePassedOnAlsoWhenNull)
{
    const char* text = "REAPER";
    void* arguments[] = {(void*)text, Int(2)};
    EXPECT_EQ((void*)(text + 2), REASCRIPT_CALL(SkipCharacters)(arguments, 2));
    arguments[0] = nullptr;
    EXPECT_EQ(nullptr, REASCRIPT_CALL(SkipCharacters)(arguments, 2));
}

TEST(ReaScriptCall, FunctionsWithoutAResultWriteToTheirArguments)
{
    double value = 0.25;
    char text[32] = "";
    bool isDone = false;
    void* arguments[] = {Int(7), &value, (void*)"pan", text, Int(sizeof(text)), &isDone};
    EXPECT_EQ(nullptr, REASCRIPT_CALL(Describe)(arguments, 6));
    EXPECT_STREQ("7 0.25 pan", text);
    EXPECT_TRUE(isDone);
}

TEST(ReaScriptCall, FunctionsWithoutArgumentsAreCalled)
{
    callCount = 0;
    EXPECT_EQ(nullptr, REASCRIPT_CALL(CountCall)(nullptr, 0));
    EXPECT_EQ(1, callCount);
}

TEST(ReaScriptCall, TheOlderFormStillWorks)
{
    void* arguments[] = {Int(-5), Int(3)};
    EXPECT_EQ(Int(-8), ReaScript::Call<&Subtract>(arguments, 2));
}

TEST(ReaScriptCall, MissingArgumentsPreventTheCall)
{
    double value = 2.;
    void* numbers[] = {Int(5), Int(3)};
    EXPECT_EQ(nullptr, REASCRIPT_CALL(Subtract)(numbers, 1));
    void* arguments[] = {&value, Int(4), Int(0)};
    EXPECT_EQ(nullptr, REASCRIPT_CALL(Scale)(arguments, 3)) << "no memory for the result";
}
