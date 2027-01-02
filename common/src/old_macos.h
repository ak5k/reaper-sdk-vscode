#pragma once

// What macOS 10.5 lacks, and our C++ library or the extensions use. cmake/macos-intel.cmake includes this before each
// C++ file, and ci/get-old-macos-tools.sh builds the C++ library with it.

#include <dlfcn.h>
#include <errno.h>
#include <mach/mach_time.h>
#include <pthread.h>
#include <stdint.h>
#include <stdlib.h>
#include <sys/time.h>
#include <time.h>

#define CLOCK_REALTIME      0
#define CLOCK_MONOTONIC_RAW 4

// malloc() aligns to 16 bytes and valloc() to a page, and free() takes both.
static inline int posix_memalign(void** result, size_t alignment, size_t size)
{
    *result = alignment <= 16 ? malloc(size) : alignment <= 4096 ? valloc(size) : nullptr;
    return *result ? 0 : ENOMEM;
}

static inline int clock_gettime(int clock, struct timespec* time)
{
    if (clock == CLOCK_REALTIME)
    {
        struct timeval now = {};
        gettimeofday(&now, nullptr);
        time->tv_sec = now.tv_sec;
        time->tv_nsec = now.tv_usec * 1000;
        return 0;
    }
    mach_timebase_info_data_t base = {};
    mach_timebase_info(&base);
    // In two parts, since the product of the whole time doesn't fit.
    uint64_t ticks = mach_absolute_time();
    uint64_t nanoseconds = ticks / base.denom * base.numer + ticks % base.denom * base.numer / base.denom;
    time->tv_sec = (time_t)(nanoseconds / 1000000000);
    time->tv_nsec = (long)(nanoseconds % 1000000000);
    return 0;
}

// Only helps to debug, so older systems go without it.
static inline int pthread_setname_np(const char* name)
{
    int (*setName)(const char*) = (int (*)(const char*))dlsym(RTLD_DEFAULT, "pthread_setname_np");
    return setName ? setName(name) : 0;
}
