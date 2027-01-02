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

# The folder that ci/get-old-linux-libs.sh has filled: link with the system libraries of an older Ubuntu.
if(CMAKE_SYSTEM_NAME STREQUAL "Linux" AND DEFINED ENV{OLD_LINUX_LIBS})
    target_sources(${PROJECT_NAME}_lib PRIVATE "${CMAKE_CURRENT_LIST_DIR}/../src/old_linux.cpp")
    # These come before the libraries that the compiler adds, and the first one that has a function wins. Without
    # --no-as-needed, the linker drops a library before link-time optimization adds a call to it, such as to pow().
    string(APPEND CMAKE_CXX_STANDARD_LIBRARIES " -Wl,--push-state,--no-as-needed")
    foreach(
        _library
        IN
        ITEMS
            libpthread.so.0
            libdl.so.2
            librt.so.1
            libm.so.6
            libc.so.6
    )
        if(NOT EXISTS "$ENV{OLD_LINUX_LIBS}/${_library}")
            message(
                FATAL_ERROR
                "There is no ${_library} in \"$ENV{OLD_LINUX_LIBS}\". Run common/ci/get-old-linux-libs.sh, and set OLD_LINUX_LIBS to its folder."
            )
        endif()
        string(APPEND CMAKE_CXX_STANDARD_LIBRARIES " \"$ENV{OLD_LINUX_LIBS}/${_library}\"")
    endforeach()
    string(APPEND CMAKE_CXX_STANDARD_LIBRARIES " -Wl,--pop-state")
endif()

# The linker for i386 on macOS is built without it, see ci/get-old-macos-tools.sh.
if(NOT CMAKE_OSX_ARCHITECTURES STREQUAL "i386")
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
endif()
