# Builds a REAPER extension from the sources in src/. Include this after project(). It makes these targets:
#   ${PROJECT_NAME}_lib    everything but src/main.cpp, src/*_test.cpp and src/testing/; needs at least one .cpp file
#   ${PROJECT_NAME}        the plug-in, with src/main.cpp
#   ${PROJECT_NAME}_tests  the unit tests
# Set TESTS_WITHOUT_MAIN before, if the fake REAPER of the tests defines the API functions itself, as src/main.cpp does.
# Set INSTALL_AFTER_BUILD before, to copy the plug-in into REAPER after each build.
# Set REAPER_TESTS before, if the extension has a run-reaper-tests.sh.
# Set CLANG_TIDY_EXTRA_CHECKS before, such as to "-readability-identifier-naming", where a project needs other rules.
# These files are used when they exist: src/config.h.in, src/res.rc, and third_party/ for headers of others.
include_guard(GLOBAL)

# The new policy fetches WDL and reaper-sdk only once per build directory. The old
# one updates them to the latest upstream commit at every configure.
cmake_policy(SET CMP0168 OLD)
include(FetchContent)

if(NOT PROJECT_NAME MATCHES "^[A-Za-z][A-Za-z0-9_]*$")
    message(
        FATAL_ERROR
        "The project name is also a C++ namespace: start with a letter, and use only letters, digits and _."
    )
endif()

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)
set(CMAKE_CXX_VISIBILITY_PRESET hidden)
set(CMAKE_VISIBILITY_INLINES_HIDDEN ON)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)

# Link the runtime statically, so REAPER loads the plug-in on PCs without the
# Visual C++ runtime. Applies only to targets created after this line.
set(CMAKE_MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<CONFIG:Debug>:Debug>")

# CMake links these builds incrementally with MSVC. After a change of several files, such a link kept an old object of the
# static library, also in the links after it. So the tests ran old code and passed.
if(MSVC)
    add_link_options($<$<CONFIG:Debug,RelWithDebInfo>:/INCREMENTAL:NO>)
endif()

# Set by windows-xp.cmake
if(WINDOWS_XP)
    add_compile_definitions(
        _WIN32_WINNT=0x0501
        WINVER=0x0501
        # Its Windows SDK lacks these two, which swap the bytes of a 64-bit number.
        htonll=_byteswap_uint64
        ntohll=_byteswap_uint64
    )
    # XP doesn't set up the thread-local data that thread-safe statics need in a DLL that is loaded later. So a static
    # in a function must not be used by two threads at once the first time.
    add_compile_options(/Zc:threadSafeInit-)
endif()

# The core library holds everything but the entry point, so tests can link to it.
add_library(${PROJECT_NAME}_lib STATIC)
file(GLOB_RECURSE _sources CONFIGURE_DEPENDS "${CMAKE_SOURCE_DIR}/src/*.cpp")
list(FILTER _sources EXCLUDE REGEX "(_test|_bench|/main)\\.cpp$|/testing/")
target_sources(${PROJECT_NAME}_lib PRIVATE ${_sources})
target_include_directories(
    ${PROJECT_NAME}_lib
    PUBLIC
        "${CMAKE_SOURCE_DIR}/src"
        "${CMAKE_CURRENT_LIST_DIR}/../src"
        "${CMAKE_BINARY_DIR}/generated"
)
if(IS_DIRECTORY "${CMAKE_SOURCE_DIR}/third_party")
    target_include_directories(${PROJECT_NAME}_lib SYSTEM PUBLIC "${CMAKE_SOURCE_DIR}/third_party")
endif()
if(EXISTS "${CMAKE_SOURCE_DIR}/src/config.h.in")
    configure_file("${CMAKE_SOURCE_DIR}/src/config.h.in" "${CMAKE_BINARY_DIR}/generated/config.h")
endif()

add_library(${PROJECT_NAME} SHARED)
target_sources(${PROJECT_NAME} PRIVATE "${CMAKE_SOURCE_DIR}/src/main.cpp")
target_link_libraries(${PROJECT_NAME} PRIVATE ${PROJECT_NAME}_lib)
if(WIN32 AND EXISTS "${CMAKE_SOURCE_DIR}/src/res.rc")
    target_sources(${PROJECT_NAME} PRIVATE "${CMAKE_SOURCE_DIR}/src/res.rc")
endif()

include("${CMAKE_CURRENT_LIST_DIR}/reaper-sdk.cmake")
include("${CMAKE_CURRENT_LIST_DIR}/compiler.cmake")
include("${CMAKE_CURRENT_LIST_DIR}/clang-tidy.cmake")

if(CMAKE_INSTALL_PREFIX_INITIALIZED_TO_DEFAULT)
    if(WIN32)
        set(USER_CONFIG_DIR "$ENV{APPDATA}")
    elseif(APPLE)
        set(USER_CONFIG_DIR "~/Library/Application Support")
    else()
        set(USER_CONFIG_DIR "~/.config")
    endif()

    set(CMAKE_INSTALL_PREFIX
        "${USER_CONFIG_DIR}/REAPER"
        CACHE PATH
        "REAPER resource path where to install the plug-in"
        FORCE
    )
endif()

if(CMAKE_OSX_ARCHITECTURES)
    list(JOIN CMAKE_OSX_ARCHITECTURES "-" ARCH_NAME)
elseif(MSVC_CXX_ARCHITECTURE_ID)
    set(ARCH_NAME ${MSVC_CXX_ARCHITECTURE_ID})
else()
    set(ARCH_NAME ${CMAKE_SYSTEM_PROCESSOR})
endif()

string(TOLOWER "${ARCH_NAME}" ARCH_NAME)
# An empty prefix, since REAPER loads only files whose names start with "reaper_".
set_target_properties(
    ${PROJECT_NAME}
    PROPERTIES
        PREFIX
            ""
        OUTPUT_NAME
            "reaper_${PROJECT_NAME}-${ARCH_NAME}"
)

# Windows installs the .dll as RUNTIME, Linux the .so and macOS the .dylib as LIBRARY.
set(REAPER_USER_PLUGINS "UserPlugins")
install(
    TARGETS
        ${PROJECT_NAME}
    RUNTIME
        DESTINATION "${REAPER_USER_PLUGINS}"
    LIBRARY
        DESTINATION "${REAPER_USER_PLUGINS}"
)

if(WIN32)
    install(FILES $<TARGET_PDB_FILE:${PROJECT_NAME}> DESTINATION "${REAPER_USER_PLUGINS}" OPTIONAL)
endif()

include("${CMAKE_CURRENT_LIST_DIR}/code-signing.cmake")

option(INSTALL_AFTER_BUILD "Install the plug-in into CMAKE_INSTALL_PREFIX after each build" OFF)
if(INSTALL_AFTER_BUILD)
    # After the signing, which also runs after the build.
    add_custom_command(
        TARGET ${PROJECT_NAME}
        POST_BUILD
        COMMAND
            ${CMAKE_COMMAND} --install "${CMAKE_BINARY_DIR}" --config $<CONFIG>
        COMMENT "Installing ${PROJECT_NAME}..."
        VERBATIM
    )
endif()

include("${CMAKE_CURRENT_LIST_DIR}/tests.cmake")
