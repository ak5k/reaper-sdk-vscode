include(CTest)
if(NOT BUILD_TESTING)
    return()
endif()

FetchContent_Declare(
    googletest
    GIT_REPOSITORY https://github.com/google/googletest
    GIT_TAG origin/main
    SYSTEM
    EXCLUDE_FROM_ALL
)
set(INSTALL_GTEST OFF)
FetchContent_MakeAvailable(googletest)
print_dependency_commit(googletest)
include(GoogleTest)

file(
    GLOB_RECURSE _test_sources
    CONFIGURE_DEPENDS
    "${CMAKE_SOURCE_DIR}/src/*_test.cpp"
    "${CMAKE_SOURCE_DIR}/src/testing/*.cpp"
    "${CMAKE_CURRENT_LIST_DIR}/../src/*_test.cpp"
)
add_executable(${PROJECT_NAME}_tests ${_test_sources})
if(NOT TESTS_WITHOUT_MAIN)
    # The tests load the plug-in through its entry point, as REAPER does.
    target_sources(${PROJECT_NAME}_tests PRIVATE "${CMAKE_SOURCE_DIR}/src/main.cpp")
endif()

# A library, so that an extension can have a fake REAPER of its own instead.
add_library(reaper_common_testing STATIC "${CMAKE_CURRENT_LIST_DIR}/../src/testing/fake_plugin_host.cpp")
target_link_libraries(
    reaper_common_testing
    PUBLIC
        ${PROJECT_NAME}_lib
        GTest::gtest
)
set_project_compile_options(reaper_common_testing)

target_link_libraries(
    ${PROJECT_NAME}_tests
    PRIVATE
        reaper_common_testing
        ${PROJECT_NAME}_lib
        GTest::gtest_main
)
set_project_compile_options(${PROJECT_NAME}_tests)
gtest_discover_tests(${PROJECT_NAME}_tests DISCOVERY_MODE PRE_TEST)

# For an extension that tests itself in a real REAPER, with a run-reaper-tests.sh that calls the one in
# common/reaper-tests. The target reaper_tests runs all tests without windows.
if(REAPER_TESTS)
    if(WIN32)
        # In PowerShell, bash can be the one of WSL. Git for Windows brings the right one.
        get_filename_component(_git_folder "${GIT_EXECUTABLE}" DIRECTORY)
        find_program(
            BASH_EXECUTABLE
            NAMES
                bash
            PATHS
                "${_git_folder}/../bin"
                "${_git_folder}/../../bin"
            NO_DEFAULT_PATH
            REQUIRED
        )
    else()
        find_program(BASH_EXECUTABLE bash REQUIRED)
    endif()
    add_custom_target(
        reaper_tests
        COMMAND
            "${BASH_EXECUTABLE}" "${CMAKE_SOURCE_DIR}/run-reaper-tests.sh" "$<TARGET_FILE:${PROJECT_NAME}>"
        DEPENDS
            ${PROJECT_NAME}
        USES_TERMINAL
        VERBATIM
    )
    if(WIN32)
        add_executable(reaper_test_host "${CMAKE_CURRENT_LIST_DIR}/../reaper-tests/reaper_test_host.cpp")
        set_project_compile_options(reaper_test_host)
        add_dependencies(reaper_tests reaper_test_host)
    endif()
endif()
