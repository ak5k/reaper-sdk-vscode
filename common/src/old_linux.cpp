// Linux builds for an older Ubuntu have this file, see cmake/old-linux.cmake. It holds what the compiler's C++ library
// has and the one of Ubuntu 18.04 lacks. The linker takes it only for a plug-in that uses it.
#include <sstream>

// For "std::ostringstream stream;"
template std::ostringstream::basic_ostringstream();
