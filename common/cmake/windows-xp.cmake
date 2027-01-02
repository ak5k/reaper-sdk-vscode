# A toolchain file for Windows XP and newer. Use it with the generator "Ninja Multi-Config" and with
# -DCMAKE_SYSTEM_PROCESSOR=x86 or x64, and name the folder that ci/get-xp-tools.py has filled in the environment variable
# XP_TOOLS. It needs no Visual Studio.
file(
    TO_CMAKE_PATH
    "$ENV{XP_TOOLS}"
    _tools
)
file(GLOB _compiler "${_tools}/Contents/VC/Tools/MSVC/*")
set(_sdk "${_tools}/msi/Microsoft.Windows.XPSupport.Msi/Program Files/Microsoft SDKs/Windows/v7.1A")
file(
    GLOB _ucrt_include
    "${_tools}/msi/Microsoft.Windows.UniversalCRT.HeadersLibsSources.Msi/Windows Kits/10/Include/*/ucrt"
)
file(GLOB _ucrt_lib "${_tools}/msi/Microsoft.Windows.UniversalCRT.HeadersLibsSources.Msi/Windows Kits/10/Lib/*/ucrt")
if(NOT EXISTS "${_compiler}/bin/Hostx64/x64/cl.exe")
    message(
        FATAL_ERROR
        "There is no compiler for Windows XP in \"${_tools}\". Run common/ci/get-xp-tools.py <folder>, and set XP_TOOLS to this folder."
    )
endif()

if(CMAKE_SYSTEM_PROCESSOR STREQUAL "x86")
    set(_sdk_lib "${_sdk}/Lib")
    set(_windows_version 5.01)
elseif(CMAKE_SYSTEM_PROCESSOR STREQUAL "x64")
    set(_sdk_lib "${_sdk}/Lib/x64")
    set(_windows_version 5.02)
else()
    message(FATAL_ERROR "Set CMAKE_SYSTEM_PROCESSOR to x86 or x64.")
endif()
set(CMAKE_SYSTEM_NAME Windows)
set(CMAKE_SYSTEM_VERSION ${_windows_version})
set(WINDOWS_XP TRUE) # for reaper-plugin.cmake
# Also for CMake's own test of the compiler: the tools have only the static runtime.
set(CMAKE_MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<CONFIG:Debug>:Debug>")

set(_bin "${_compiler}/bin/Hostx64/${CMAKE_SYSTEM_PROCESSOR}")
set(CMAKE_C_COMPILER "${_bin}/cl.exe")
set(CMAKE_CXX_COMPILER "${_bin}/cl.exe")
set(CMAKE_LINKER "${_bin}/link.exe")
set(CMAKE_AR "${_bin}/lib.exe")
set(CMAKE_RC_COMPILER "${_sdk}/Bin/RC.Exe")
set(CMAKE_MT "${_sdk}/Bin/mt.exe")

foreach(_folder IN ITEMS "${_compiler}/include" "${_ucrt_include}" "${_sdk}/Include")
    string(APPEND _includes " /I\"${_folder}\"")
endforeach()
foreach(
    _folder
    IN
    ITEMS
        "${_compiler}/lib/${CMAKE_SYSTEM_PROCESSOR}"
        "${_ucrt_lib}/${CMAKE_SYSTEM_PROCESSOR}"
        "${_sdk_lib}"
)
    string(APPEND _libraries " /LIBPATH:\"${_folder}\"")
endforeach()
# As the toolset v141_xp of Visual Studio sets it, for headers that differ in the SDK for XP.
set(CMAKE_C_FLAGS_INIT "/D_USING_V110_SDK71_${_includes}")
set(CMAKE_CXX_FLAGS_INIT "/D_USING_V110_SDK71_${_includes}")
set(CMAKE_RC_FLAGS_INIT "${_includes}")
set(CMAKE_EXE_LINKER_FLAGS_INIT "/SUBSYSTEM:CONSOLE,${_windows_version}${_libraries}")
set(CMAKE_SHARED_LINKER_FLAGS_INIT "/SUBSYSTEM:WINDOWS,${_windows_version}${_libraries}")
list(APPEND CMAKE_TRY_COMPILE_PLATFORM_VARIABLES CMAKE_SYSTEM_PROCESSOR)
