cmake_minimum_required(VERSION 3.31)

# The new policy fetches WDL and reaper-sdk only once per build directory. The old
# one updates them to the latest upstream commit at every configure.
cmake_policy(SET CMP0168 OLD)

include(cmake/prepare.cmake)

project(
    MyPlugin
    VERSION ${_version}
    LANGUAGES
        C
        CXX
)
if(NOT PROJECT_NAME MATCHES "^[A-Za-z][A-Za-z0-9_]*$")
    message(FATAL_ERROR "The project name is also a C++ namespace: use only letters, digits and _.")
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

# The core library holds everything but the entry point, so tests can link to it.
add_library(${PROJECT_NAME}_lib STATIC)
file(GLOB_RECURSE SOURCES CONFIGURE_DEPENDS "${CMAKE_SOURCE_DIR}/src/*.cpp")
list(FILTER SOURCES EXCLUDE REGEX "(_test|_bench|/main)\\.cpp$|/testing/")
target_sources(${PROJECT_NAME}_lib PRIVATE ${SOURCES})
target_include_directories(
    ${PROJECT_NAME}_lib
    PUBLIC
        "${CMAKE_SOURCE_DIR}/src"
        "${CMAKE_BINARY_DIR}/generated"
)
target_include_directories(${PROJECT_NAME}_lib SYSTEM PUBLIC "${CMAKE_SOURCE_DIR}/third_party")
configure_file("${CMAKE_SOURCE_DIR}/src/config.h.in" "${CMAKE_BINARY_DIR}/generated/config.h")

add_library(${PROJECT_NAME} SHARED)
# add_executable(${PROJECT_NAME})
target_sources(${PROJECT_NAME} PRIVATE "${CMAKE_SOURCE_DIR}/src/main.cpp")
target_link_libraries(${PROJECT_NAME} PRIVATE ${PROJECT_NAME}_lib)

list(APPEND CMAKE_MODULE_PATH "${CMAKE_CURRENT_SOURCE_DIR}/cmake")
include(cmake/reaper-plugin.cmake)
include(cmake/compiler.cmake)
include(cmake/clang-tidy.cmake)
include(cmake/code-signing.cmake)
include(cmake/packaging.cmake)
include(cmake/tests.cmake)
include(cmake/benchmarks.cmake)

add_custom_command(
    TARGET ${PROJECT_NAME}
    POST_BUILD
    COMMAND
        ${CMAKE_COMMAND} --install "${CMAKE_BINARY_DIR}" --config $<CONFIG>
    COMMENT "Installing ${PROJECT_NAME}..."
    VERBATIM
)
