#include "fake_reaper.h"

#include <reaper_plugin_functions.h>

// For example, with a function in front of this list:
//
//     static int FakeCountTracks(ReaProject*)
//     {
//         return 2;
//     }
//
//     FAKE(CountTracks),
//
// ShowConsoleMsg and plugin_register are always there.
static const std::vector<FakeFunction> FAKE_FUNCTIONS = {};

void ResetFakeReaper()
{
    ResetFakeHost(FAKE_FUNCTIONS);
}
