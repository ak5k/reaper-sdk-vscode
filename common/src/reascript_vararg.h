#pragma once

#include <stddef.h>
#include <stdint.h>
#include <type_traits>
#include <utility>

// Lets ReaScripts call a function of a REAPER extension. REAPER passes the arguments
// of a script as an array of pointers, and REASCRIPT_CALL() is a function that turns
// them into those of the given one:
//
//     static double GetValue(int device, const char* name);
//     plugin_register("APIvararg_GetValue", (void*)REASCRIPT_CALL(GetValue));
//
// API_GetValue and APIdef_GetValue have to be registered, too. A function can have
// arguments of the types int, bool, double and any pointer, and also return them or
// nothing. See APIvararg_ in reaper_plugin.h. Needs only C++14.
//
// NOLINTNEXTLINE(bugprone-macro-parentheses): C++14 does not allow them in a template argument
#define REASCRIPT_CALL(function) (&ReaScript::TypedCall<decltype(&function), &function>)

namespace ReaScript
{

// An int is in the pointer itself, and a double is in the memory that it points to.
template <typename Type>
Type ReadArgument(void* argument)
{
    static_assert(!std::is_same<Type, float>::value, "ReaScript has only double");
    return (Type)(intptr_t)argument; // NOLINT(performance-no-int-to-ptr): REAPER dictates it
}

template <>
inline double ReadArgument<double>(void* argument)
{
    return *(double*)argument;
}

// The compiler picks one of these three by the type of the result.
template <typename Result, typename... Types, size_t... Indexes>
void* CallWithArguments(Result (*function)(Types...), void** arguments, int, std::index_sequence<Indexes...>)
{
    static_assert(!std::is_same<Result, float>::value, "ReaScript has only double");
    // NOLINTNEXTLINE(performance-no-int-to-ptr): REAPER dictates it
    return (void*)(intptr_t)function(ReadArgument<Types>(arguments[Indexes])...);
}

template <typename... Types, size_t... Indexes>
void* CallWithArguments(void (*function)(Types...), void** arguments, int, std::index_sequence<Indexes...>)
{
    function(ReadArgument<Types>(arguments[Indexes])...);
    return nullptr;
}

template <typename... Types, size_t... Indexes>
void* CallWithArguments(double (*function)(Types...), void** arguments, int count, std::index_sequence<Indexes...>)
{
    double* result = (double*)arguments[count - 1];
    *result = function(ReadArgument<Types>(arguments[Indexes])...);
    return result;
}

template <typename Result, typename... Types>
void* CallFunction(Result (*function)(Types...), void** arguments, int count)
{
    // For a double, REAPER adds an argument that points to the memory for the result.
    int neededCount = (int)sizeof...(Types) + (std::is_same<Result, double>::value ? 1 : 0);
    if (count < neededCount)
    {
        return nullptr;
    }
    return CallWithArguments(function, arguments, count, std::index_sequence_for<Types...>());
}

template <typename Function, Function function>
void* TypedCall(void** arguments, int count)
{
    return CallFunction(function, arguments, count);
}

// The older form, &ReaScript::Call<&GetValue>, for extensions that don't use REASCRIPT_CALL() yet.
#if __cplusplus >= 201703L || (defined(_MSVC_LANG) && _MSVC_LANG >= 201703L)
template <auto function>
void* Call(void** arguments, int count)
{
    return CallFunction(function, arguments, count);
}
#endif

} // namespace ReaScript
