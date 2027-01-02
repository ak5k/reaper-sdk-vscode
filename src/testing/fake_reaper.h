#pragma once

#include <testing/fake_plugin_host.h>

// Call this at the start of each test. It makes the API functions in the list in fake_reaper.cpp available to the
// plug-in. Add fakes of those that your plug-in uses there, with what they need to remember.
void ResetFakeReaper();
