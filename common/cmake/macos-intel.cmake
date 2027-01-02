# A toolchain file for Intel Macs from macOS 10.6 on. Use it with -DCMAKE_OSX_ARCHITECTURES=x86_64 or i386, and name the
# folder that ci/get-old-macos-tools.sh has filled in the environment variable OLD_MACOS_TOOLS. It compiles
# with the headers of the macOS 10.14 SDK, and links with the libraries of the 10.6 SDK, so a function that macOS 10.6
# lacks is an error.
set(_tools "$ENV{OLD_MACOS_TOOLS}")
if(NOT IS_DIRECTORY "${_tools}/MacOSX10.14.sdk")
    message(
        FATAL_ERROR
        "There is no macOS 10.14 SDK in \"${_tools}\". Run common/ci/get-old-macos-tools.sh <folder>, and set OLD_MACOS_TOOLS to this folder."
    )
endif()

set(CMAKE_OSX_SYSROOT "${_tools}/MacOSX10.14.sdk" CACHE PATH "")
set(CMAKE_OSX_DEPLOYMENT_TARGET "10.6" CACHE STRING "")

# macOS has a modern C++ library only since 10.7, so the plug-in contains its own.
set(_cxx "${_tools}/c++/${CMAKE_OSX_ARCHITECTURES}")
set(CMAKE_CXX_FLAGS_INIT "-nostdinc++ -isystem \"${_cxx}/include/c++/v1\"")
set(CMAKE_CXX_STANDARD_LIBRARIES_INIT
    "\"${_cxx}/lib/libc++.a\" \"${_cxx}/lib/libc++abi.a\" \"${_cxx}/lib/libold_macos.a\""
)

# Xcode 27 still compiles for these systems, but can't link for i386 or macOS 10.6. The last -isysroot wins.
set(_link_flags "\"--ld-path=${_tools}/ld\" -nostdlib++ -isysroot \"${_tools}/MacOSX10.6.sdk\"")
set(CMAKE_EXE_LINKER_FLAGS_INIT "${_link_flags}")
set(CMAKE_SHARED_LINKER_FLAGS_INIT "${_link_flags}")
list(APPEND CMAKE_TRY_COMPILE_PLATFORM_VARIABLES CMAKE_OSX_ARCHITECTURES)
