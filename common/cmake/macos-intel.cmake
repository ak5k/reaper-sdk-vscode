# A toolchain file for Intel Macs from macOS 10.9 on. Use it with -DCMAKE_OSX_ARCHITECTURES=x86_64 or i386, and name the
# folder that ci/get-old-macos-tools.sh has filled in the environment variable OLD_MACOS_TOOLS. It links with the
# libraries of the macOS 10.9 SDK, so a function that macOS 10.9 lacks is an error.
set(_tools "$ENV{OLD_MACOS_TOOLS}")
if(NOT IS_DIRECTORY "${_tools}/MacOSX10.9.sdk")
    message(
        FATAL_ERROR
        "There is no macOS 10.9 SDK in \"${_tools}\". Run common/ci/get-old-macos-tools.sh <folder>, and set OLD_MACOS_TOOLS to this folder."
    )
endif()

set(CMAKE_OSX_SYSROOT "${_tools}/MacOSX10.9.sdk" CACHE PATH "")
set(CMAKE_OSX_DEPLOYMENT_TARGET "10.9" CACHE STRING "")

# The old SDK has no headers of the C++ library.
execute_process(
    COMMAND
        xcrun --sdk macosx --show-sdk-path
    OUTPUT_VARIABLE _current_sdk
    OUTPUT_STRIP_TRAILING_WHITESPACE
    COMMAND_ERROR_IS_FATAL ANY
)
set(CMAKE_CXX_FLAGS_INIT "-nostdinc++ -isystem \"${_current_sdk}/usr/include/c++/v1\"")

# Xcode 27 still compiles for i386, but can't link it.
if(CMAKE_OSX_ARCHITECTURES STREQUAL "i386")
    set(CMAKE_EXE_LINKER_FLAGS_INIT "\"--ld-path=${_tools}/ld\"")
    set(CMAKE_SHARED_LINKER_FLAGS_INIT "\"--ld-path=${_tools}/ld\"")
endif()
list(APPEND CMAKE_TRY_COMPILE_PLATFORM_VARIABLES CMAKE_OSX_ARCHITECTURES)
