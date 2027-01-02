# Fetches WDL and the REAPER SDK, and finds the REAPER API functions that the sources use.
include_guard(GLOBAL)

# WDL, reaper-sdk and GoogleTest follow a branch, so the log has to tell what a build contains.
function(print_dependency_commit name)
    execute_process(
        COMMAND
            ${GIT_EXECUTABLE} log -1 --format=%H
        WORKING_DIRECTORY "${${name}_SOURCE_DIR}"
        OUTPUT_VARIABLE _commit
        OUTPUT_STRIP_TRAILING_WHITESPACE
    )
    message(STATUS "${name} commit: ${_commit}")
endfunction()

FetchContent_Declare(
    WDL
    GIT_REPOSITORY https://github.com/justinfrankel/WDL
    GIT_TAG origin/main
    SYSTEM
    EXCLUDE_FROM_ALL
)

FetchContent_Declare(
    reaper-sdk
    GIT_REPOSITORY https://github.com/justinfrankel/reaper-sdk
    GIT_TAG origin/main
    SYSTEM
    EXCLUDE_FROM_ALL
)

FetchContent_MakeAvailable(
    WDL
    reaper-sdk
)

print_dependency_commit(wdl)
print_dependency_commit(reaper-sdk)

# FindWDL.cmake resolves from this variable.
list(APPEND CMAKE_MODULE_PATH "${CMAKE_CURRENT_LIST_DIR}")
set(WDL_ROOT_DIR "${wdl_SOURCE_DIR}")
find_package(WDL REQUIRED)

if(NOT WIN32)
    # reaper_plugin.h includes ../WDL/swell/swell.h.
    file(
        CREATE_LINK
            "${wdl_SOURCE_DIR}/WDL"
            "${reaper-sdk_SOURCE_DIR}/WDL"
        SYMBOLIC
    )
endif()

add_library(reaper-sdk INTERFACE)
target_include_directories(reaper-sdk SYSTEM INTERFACE "${reaper-sdk_SOURCE_DIR}/sdk")
target_link_libraries(reaper-sdk INTERFACE WDL::WDL)
target_link_libraries(${PROJECT_NAME}_lib PUBLIC reaper-sdk)
if(WIN32)
    target_compile_definitions(${PROJECT_NAME}_lib PUBLIC NOMINMAX)
endif()

# main.cpp imports the REAPER API functions that the sources use.
file(
    GLOB_RECURSE _reaper_api_users
    CONFIGURE_DEPENDS
    "${CMAKE_SOURCE_DIR}/src/*.cpp"
    "${CMAKE_SOURCE_DIR}/src/*.h"
    "${CMAKE_SOURCE_DIR}/src/*.hpp"
    "${CMAKE_SOURCE_DIR}/third_party/*.h"
    "${CMAKE_SOURCE_DIR}/third_party/*.hpp"
    "${CMAKE_CURRENT_LIST_DIR}/../src/*.h"
)
list(FILTER _reaper_api_users EXCLUDE REGEX "_(test|bench)\\.cpp$|/testing/")
set(_reaper_sdk_header "${reaper-sdk_SOURCE_DIR}/sdk/reaper_plugin_functions.h")
set(_reaper_api_wants "${CMAKE_BINARY_DIR}/generated/reaper_api_wants.h")
add_custom_command(
    OUTPUT
        "${_reaper_api_wants}"
    COMMAND
        ${CMAKE_COMMAND} "-DSDK_HEADER=${_reaper_sdk_header}" "-DSOURCES=${_reaper_api_users}"
        "-DOUTPUT=${_reaper_api_wants}" -P "${CMAKE_CURRENT_LIST_DIR}/reaper-api-wants.cmake"
    DEPENDS
        ${_reaper_api_users}
        "${_reaper_sdk_header}"
        "${CMAKE_CURRENT_LIST_DIR}/reaper-api-wants.cmake"
    COMMENT "Finding the REAPER API functions in use..."
    VERBATIM
)
# In the library, so that the header exists before the plug-in and the tests compile main.cpp.
target_sources(${PROJECT_NAME}_lib PRIVATE "${_reaper_api_wants}")
