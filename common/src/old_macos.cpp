// What macOS 10.6 lacks, and our C++ library uses. ci/get-old-macos-tools.sh builds this for cmake/macos-intel.cmake.

#include <mach/mach_time.h>
#include <stdint.h>
#include <sys/time.h>
#include <time.h>

// Hidden, so that it can't mix with the one of the system. macOS has it since 10.12.
extern "C" __attribute__((visibility("hidden"))) int clock_gettime(clockid_t clock, struct timespec* time)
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
    time->tv_sec = nanoseconds / 1000000000;
    time->tv_nsec = nanoseconds % 1000000000;
    return 0;
}
