# A toolchain file for Intel Macs from macOS 10.9 on. Use it with -DCMAKE_OSX_ARCHITECTURES=x86_64 or i386, and name the
# folder of the macOS 10.9 SDK in the environment variable OLD_MACOS_SDK. It links with the libraries of that SDK, so a
# function that macOS 10.9 lacks is an error.
# i386 needs the old linker, which Xcode 27 doesn't have any more.
if(NOT IS_DIRECTORY "$ENV{OLD_MACOS_SDK}")
    message(FATAL_ERROR "The environment variable OLD_MACOS_SDK doesn't name a folder.")
endif()

set(CMAKE_OSX_SYSROOT "$ENV{OLD_MACOS_SDK}" CACHE PATH "")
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

if(CMAKE_OSX_ARCHITECTURES STREQUAL "i386")
    set(CMAKE_EXE_LINKER_FLAGS_INIT "-Wl,-ld_classic")
    set(CMAKE_SHARED_LINKER_FLAGS_INIT "-Wl,-ld_classic")
endif()
list(APPEND CMAKE_TRY_COMPILE_PLATFORM_VARIABLES CMAKE_OSX_ARCHITECTURES)
