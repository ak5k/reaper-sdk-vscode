cmake_minimum_required(VERSION 4.2)

set(PROJECT_VENDOR "MyUsername")
set(USE_GIT_HOOKS ON)
set(INSTALL_AFTER_BUILD ON)
include(common/cmake/prepare.cmake)

project(
    MyPlugin
    VERSION ${_version}
    LANGUAGES
        C
        CXX
)

include(common/cmake/reaper-plugin.cmake)
include(cmake/packaging.cmake)
include(cmake/benchmarks.cmake)
