# System requirements

For the released files of a [REAPER](https://www.reaper.fm/) extension that links here. They need nothing else installed.

| System | Files with these endings | Oldest version |
| --- | --- | --- |
| Windows | `-x86.dll`, `-x64.dll` | XP SP3, or XP x64 SP2 |
| Windows on ARM | `-arm64ec.dll` | 11 |
| Mac with an Intel processor | `-i386.dylib`, `-x86_64.dylib` | Mac OS X 10.6 |
| Mac with an Apple processor | `-arm64.dylib` | macOS 11 |
| Linux | `-x86_64.so`, `-i686.so`, `-aarch64.so`, `-armv7l.so` | Ubuntu 18.04, or another with glibc 2.27 |

- **Take the file that fits your REAPER**, not your computer: a 32-bit REAPER needs a 32-bit file, also on a 64-bit system.
- An extension can need a newer version of REAPER, or more than this. Its README tells.
- Run on the oldest version: the files for Windows x86 and x64, Intel Macs, and Linux x86_64. Not run there: those for Apple processors, and for ARM on Windows and Linux.
