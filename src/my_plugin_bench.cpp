#include "my_plugin.h"

#include <benchmark/benchmark.h>

static void BenchReaScriptAPIFunctionExample(benchmark::State& state)
{
    char copy[64] = "";
    double sum = 0.;
    int addend = 4;
    for (auto _ : state)
    {
        int square =
            PROJECT_NAME::ReaScriptAPIFunctionExample(3, true, 0.5, "some text", 9, &addend, &sum, copy, sizeof(copy));
        benchmark::DoNotOptimize(square);
        benchmark::DoNotOptimize(copy);
    }
}

BENCHMARK(BenchReaScriptAPIFunctionExample);
BENCHMARK_MAIN();
