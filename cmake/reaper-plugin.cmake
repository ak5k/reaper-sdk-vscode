include_guard(GLOBAL)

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

# WDL and reaper-sdk follow a branch, so the log has to tell what a build contains.
foreach(dependency wdl reaper-sdk)
    execute_process(
        COMMAND
            ${GIT_EXECUTABLE} log -1 --format=%H
        WORKING_DIRECTORY ${${dependency}_SOURCE_DIR}
        OUTPUT_VARIABLE DEPENDENCY_COMMIT
        OUTPUT_STRIP_TRAILING_WHITESPACE
    )
    message(STATUS "${dependency} commit: ${DEPENDENCY_COMMIT}")
endforeach()

# FindWDL.cmake resolves from this variable.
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
    target_compile_definitions(
        ${PROJECT_NAME}_lib
        PUBLIC
            NOMINMAX
            UNICODE
    )
endif()

# main.cpp imports the REAPER API functions that the sources use.
file(
    GLOB_RECURSE _reaper_api_users
    CONFIGURE_DEPENDS
    "${CMAKE_SOURCE_DIR}/src/*.cpp"
    "${CMAKE_SOURCE_DIR}/src/*.h"
)
list(FILTER _reaper_api_users EXCLUDE REGEX "_(test|bench)\\.cpp$|/testing/")
set(_reaper_sdk_header "${reaper-sdk_SOURCE_DIR}/sdk/reaper_plugin_functions.h")
set(_reaper_api_wants "${CMAKE_BINARY_DIR}/generated/reaper_api_wants.h")
add_custom_command(
    OUTPUT
        "${_reaper_api_wants}"
    COMMAND
        ${CMAKE_COMMAND} "-DSDK_HEADER=${_reaper_sdk_header}" "-DSOURCES=${_reaper_api_users}"
        "-DOUTPUT=${_reaper_api_wants}" -P "${CMAKE_SOURCE_DIR}/cmake/reaper-api-wants.cmake"
    DEPENDS
        ${_reaper_api_users}
        "${_reaper_sdk_header}"
        "${CMAKE_SOURCE_DIR}/cmake/reaper-api-wants.cmake"
    COMMENT "Finding the REAPER API functions in use..."
    VERBATIM
)
# In the library, so that the header exists before the plug-in and the tests compile main.cpp.
target_sources(${PROJECT_NAME}_lib PRIVATE "${_reaper_api_wants}")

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
