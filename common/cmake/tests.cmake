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
target_link_libraries(
    ${PROJECT_NAME}_tests
    PRIVATE
        ${PROJECT_NAME}_lib
        GTest::gtest_main
)
set_project_compile_options(${PROJECT_NAME}_tests)
gtest_discover_tests(${PROJECT_NAME}_tests DISCOVERY_MODE PRE_TEST)
