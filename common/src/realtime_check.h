#pragma once

// Lets the realtime sanitizer of Clang (RTSan) check the functions that REAPER and scripts call. Mark all of them but
// the entry point:
//
//     static bool OnAction(KbdSectionInfo*, int command, int value, int, int, HWND) REALTIME_CHECKED
//     {
//
// In the preset rtsan, any use of the heap, lock, file access or wait then ends the test, from the start of the
// function to its end and in all that it calls. So keep strings and containers between the calls, and reserve them when
// the extension starts. In all other builds the word does nothing, and a container that gets too small just grows.
//
// ALLOW_BLOCKING_HERE() turns the check off until the end of the scope, for what can't be done without, such as writing
// a file. Say why in a comment.

#if defined(__has_feature)
#if __has_feature(realtime_sanitizer)
#define HAS_REALTIME_CHECK
#endif
#endif

#ifdef HAS_REALTIME_CHECK

#include <sanitizer/rtsan_interface.h>

// Clang wants noexcept with nonblocking. So an exception must not leave the function.
#define REALTIME_CHECKED      noexcept [[clang::nonblocking]]
#define ALLOW_BLOCKING_HERE() __rtsan::ScopedDisabler allowBlockingHere

// Gives a function to use in place of a fake one of REAPER, which may do what it likes. When the fake calls the
// extension back, that isn't checked either.
#define WITHOUT_CHECK(function) (&RealtimeCheck::Unchecked<decltype(&function), &function>::Call)

namespace RealtimeCheck
{

template <typename Function, Function function>
struct Unchecked;

template <typename Result, typename... Types, Result (*function)(Types...)>
struct Unchecked<Result (*)(Types...), function>
{
    static Result Call(Types... arguments)
    {
        ALLOW_BLOCKING_HERE();
        return function(arguments...);
    }
};

} // namespace RealtimeCheck

#else

#define REALTIME_CHECKED
#define ALLOW_BLOCKING_HERE()   static_assert(true, "")
#define WITHOUT_CHECK(function) function

#endif
