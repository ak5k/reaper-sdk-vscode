#pragma once

#include <stddef.h>
#include <stdint.h>
#include <type_traits>
#include <utility>

// Lets ReaScripts call a function of a REAPER extension. REAPER passes the arguments
// of a script as an array of pointers, and Call() turns them into those of the function:
//
//     static double GetValue(int device, const char* name);
//     plugin_register("APIvararg_GetValue", (void*)&ReaScript::Call<&GetValue>);
//
// API_GetValue and APIdef_GetValue have to be registered, too. A function can have
// arguments of the types int, bool, double and any pointer, and also return them or
// nothing. See APIvararg_ in reaper_plugin.h.

namespace ReaScript
{

// An int is in the pointer itself, and a double is in the memory that it points to.
template <typename Type>
Type ReadArgument(void* argument)
{
    static_assert(!std::is_same_v<Type, float>, "ReaScript has only double");
    if constexpr (std::is_same_v<Type, double>)
    {
        return *(double*)argument;
    }
    else
    {
        return (Type)(intptr_t)argument; // NOLINT(performance-no-int-to-ptr): REAPER dictates it
    }
}

template <typename Result, typename... Types, size_t... Indexes>
void* CallWithArguments(Result (*function)(Types...), void** arguments, int count, std::index_sequence<Indexes...>)
{
    static_assert(!std::is_same_v<Result, float>, "ReaScript has only double");
    // For a double, REAPER adds an argument that points to the memory for the result.
    int neededCount = (int)sizeof...(Types) + (std::is_same_v<Result, double> ? 1 : 0);
    if (count < neededCount)
    {
        return nullptr;
    }

    if constexpr (std::is_void_v<Result>)
    {
        function(ReadArgument<Types>(arguments[Indexes])...);
        return nullptr;
    }
    else if constexpr (std::is_same_v<Result, double>)
    {
        double* result = (double*)arguments[count - 1];
        *result = function(ReadArgument<Types>(arguments[Indexes])...);
        return result;
    }
    else
    {
        // NOLINTNEXTLINE(performance-no-int-to-ptr): REAPER dictates it
        return (void*)(intptr_t)function(ReadArgument<Types>(arguments[Indexes])...);
    }
}

template <typename Result, typename... Types>
void* CallFunction(Result (*function)(Types...), void** arguments, int count)
{
    return CallWithArguments(function, arguments, count, std::index_sequence_for<Types...>());
}

template <auto function>
void* Call(void** arguments, int count)
{
    return CallFunction(function, arguments, count);
}

} // namespace ReaScript
