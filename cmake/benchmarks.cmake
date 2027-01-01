option(ENABLE_BENCHMARK_TESTS "Build the benchmarks and run them with CTest" OFF)
if(NOT ENABLE_BENCHMARK_TESTS)
    return()
endif()

FetchContent_Declare(
    googlebenchmark
    GIT_REPOSITORY https://github.com/google/benchmark
    GIT_TAG origin/main
    SYSTEM
    EXCLUDE_FROM_ALL
)
set(BENCHMARK_ENABLE_TESTING OFF)
set(BENCHMARK_ENABLE_INSTALL OFF)
set(BENCHMARK_ENABLE_WERROR OFF)
FetchContent_MakeAvailable(googlebenchmark)

file(GLOB_RECURSE _benchmark_sources CONFIGURE_DEPENDS "${CMAKE_SOURCE_DIR}/src/*_bench.cpp")
add_executable(
    ${PROJECT_NAME}_benchmarks
    ${_benchmark_sources}
    "${CMAKE_SOURCE_DIR}/src/main.cpp"
)
target_link_libraries(
    ${PROJECT_NAME}_benchmarks
    PRIVATE
        ${PROJECT_NAME}_lib
        benchmark::benchmark
)
set_project_compile_options(${PROJECT_NAME}_benchmarks)

set(_benchmark_output_dir "${CMAKE_BINARY_DIR}/benchmarks")
file(MAKE_DIRECTORY "${_benchmark_output_dir}")
string(TIMESTAMP _benchmark_timestamp "%Y%m%d-%H%M%S")

enable_testing()
add_test(
    NAME run_benchmarks
    COMMAND
        ${PROJECT_NAME}_benchmarks --benchmark_out=${_benchmark_output_dir}/benchmark-${_benchmark_timestamp}.json
)
set_tests_properties(
    run_benchmarks
    PROPERTIES
        LABELS
            benchmark
)
