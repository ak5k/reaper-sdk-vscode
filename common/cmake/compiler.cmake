include_guard(GLOBAL)

option(WARNINGS_AS_ERRORS "Treat compiler warnings as errors, as CI does" OFF)

# --- Warning flags (edit these to taste) ---
set(PROJECT_MSVC_WARNING_FLAGS
    /W3
    $<$<BOOL:${WARNINGS_AS_ERRORS}>:/WX>
    /wd4018 # signed/unsigned mismatch
    /wd4244 # conversion, possible loss of data
    /wd4267 # size_t to int conversion
    /wd4305 # truncation from double to float
    /wd4838 # narrowing conversion
    /wd4996 # "unsafe" standard C functions such as strncpy
)
set(PROJECT_GCC_CLANG_WARNING_FLAGS
    -Wall
    -Wextra
    $<$<BOOL:${WARNINGS_AS_ERRORS}>:-Werror>
    -Wno-conversion
    -Wno-sign-conversion
    -Wno-sign-compare
    -Wno-float-conversion
    -Wno-narrowing
    # REAPER's callbacks have parameters that a plug-in doesn't always use.
    -Wno-unused-parameter
    $<$<CXX_COMPILER_ID:GNU>:-Wno-arith-conversion>
)

if(MSVC)
    set(_compile_flags
        ${PROJECT_MSVC_WARNING_FLAGS}
        /utf-8
        /EHsc
        # Optimized debugging, intrinsics, pooled strings, COMDAT functions and data
        $<$<NOT:$<CONFIG:Debug>>:/Zo>
        $<$<NOT:$<CONFIG:Debug>>:/Oi>
        $<$<NOT:$<CONFIG:Debug>>:/GF>
        $<$<NOT:$<CONFIG:Debug>>:/Gy>
        $<$<NOT:$<CONFIG:Debug>>:/Gw>
        $<$<NOT:$<CONFIG:Debug>>:/Zc:inline>
    )
    set(_link_flags
        # Drop unreferenced code and duplicate sections
        $<$<NOT:$<CONFIG:Debug>>:/OPT:REF>
        $<$<NOT:$<CONFIG:Debug>>:/OPT:ICF>
        # Store the file name of the PDB instead of its full path
        /PDBALTPATH:%_PDB%
    )
else()
    set(_compile_flags
        ${PROJECT_GCC_CLANG_WARNING_FLAGS}
        -fdiagnostics-color
        -fstack-protector-strong
        # REAPER and WDL expect a signed char, also on ARM.
        -fsigned-char
        $<$<NOT:$<CONFIG:Debug>>:-ffunction-sections>
        $<$<NOT:$<CONFIG:Debug>>:-fdata-sections>
        # Compilers from Ubuntu's amd64v3 packages, as on GitHub's runners, target
        # CPUs with AVX2 by default. REAPER also runs on older CPUs.
        $<$<AND:$<PLATFORM_ID:Linux>,$<STREQUAL:${CMAKE_SYSTEM_PROCESSOR},x86_64>>:-march=x86-64>
    )
    if(APPLE)
        # The headers can be newer than the oldest macOS that the plug-in runs on.
        list(APPEND _compile_flags -Werror=unguarded-availability)
        set(_link_flags $<$<NOT:$<CONFIG:Debug>>:-Wl,-dead_strip>)
    else()
        set(_link_flags $<$<NOT:$<CONFIG:Debug>>:-Wl,--gc-sections>)
    endif()
endif()

function(set_project_compile_options target)
    target_compile_options(${target} PRIVATE ${_compile_flags})
endfunction()

set_project_compile_options(${PROJECT_NAME}_lib)
set_project_compile_options(${PROJECT_NAME})
target_link_options(${PROJECT_NAME} PRIVATE ${_link_flags})

include("${CMAKE_CURRENT_LIST_DIR}/old-linux.cmake")

set_target_properties(
    ${PROJECT_NAME}
    ${PROJECT_NAME}_lib
    PROPERTIES
        INTERPROCEDURAL_OPTIMIZATION_RELEASE
            TRUE
        INTERPROCEDURAL_OPTIMIZATION_RELWITHDEBINFO
            TRUE
        INTERPROCEDURAL_OPTIMIZATION_MINSIZEREL
            TRUE
)
