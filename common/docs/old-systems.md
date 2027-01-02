# Old systems

The extensions run on nearly all systems that REAPER or ReaPack supports. Only the age of the target matters, not that of the build tools: use the newest tools, and an older one only where the newest can't reach the target.

| Plug-in | Oldest system | Built with | Why not newer |
| --- | --- | --- | --- |
| Windows x86, x64 | XP SP3, XP x64 SP2 | compiler 14.16 of Visual Studio 2017, and the Windows SDK 7.1A | newer compilers use functions that XP lacks |
| Windows arm64ec | 11 | newest Visual Studio | |
| macOS x86_64, i386 | 10.9 | newest Xcode, with the macOS 10.9 SDK, and for i386 with the linker ld64 | Xcode 27 can't link i386, but still compiles for it |
| macOS arm64 | 11.0 | Xcode 26 | Xcode 27 supports only macOS 12 and newer |
| Linux, 4 architectures | Ubuntu 18.04 (glibc 2.27) | GCC of Ubuntu 20.04, in a container, with the system libraries of 18.04 | the C++ library of a newer compiler needs a newer system |

The builds for these old systems need no old runner and no installer: a script gets what they need in fixed versions, and CMake uses it. They also work on your own computer.

For Windows XP, [get-xp-tools.py](../ci/get-xp-tools.py) downloads the compiler, libraries and SDK from Microsoft; the licence terms of the Visual Studio Build Tools apply. In Git Bash, with Ninja:

```sh
python common/ci/get-xp-tools.py D:/xp-tools
export XP_TOOLS=D:/xp-tools
cmake -B build/xp-x86 -G "Ninja Multi-Config" -DBUILD_TESTING=OFF -DCMAKE_SYSTEM_PROCESSOR=x86 \
  -DCMAKE_TOOLCHAIN_FILE=common/cmake/windows-xp.cmake "-DCMAKE_INSTALL_PREFIX=$PWD/build/xp-x86/install"
cmake --build build/xp-x86 --config Release
```

Keep a copy of this folder: nobody else can make this compiler, in case Microsoft takes the files offline.

For the Intel Macs, [get-old-macos-tools.sh](../ci/get-old-macos-tools.sh) gets the SDK and builds the linker, whose source is open:

```sh
common/ci/get-old-macos-tools.sh ~/old-macos-tools
export OLD_MACOS_TOOLS=~/old-macos-tools
cmake -B build/i386 -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=OFF -DCMAKE_OSX_ARCHITECTURES=i386 \
  -DCMAKE_TOOLCHAIN_FILE=common/cmake/macos-intel.cmake "-DCMAKE_INSTALL_PREFIX=$PWD/build/i386/install"
cmake --build build/i386 --parallel
```

The i386 build has no link-time optimization, since the linker is built without it.

For Linux, [get-old-linux-libs.sh](../ci/get-old-linux-libs.sh) downloads the system libraries of Ubuntu 18.04. Use them in Ubuntu 20.04, such as in a container, with its `g++` and the latest CMake:

```sh
common/ci/get-old-linux-libs.sh x86_64 ~/old-linux-libs
export OLD_LINUX_LIBS=~/old-linux-libs
cmake -B build/linux-old -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=OFF "-DCMAKE_INSTALL_PREFIX=$PWD/build/linux-old/install"
cmake --build build/linux-old --parallel
```

- The compiler of Ubuntu 18.04 itself doesn't build SWELL, and GitHub's own steps don't run in its container.
- The linker takes each function from the first library that has it, so the old ones come first. Otherwise, `pow`, `exp` and `log` need glibc 2.29, and `fcntl` in a 32-bit plug-in needs 2.28.
- The C++ library stays that of the user's system. [old_linux.cpp](../src/old_linux.cpp) holds the one function that 18.04 lacks.

An extension with JUCE can't follow: JUCE needs Windows 10 1607 and macOS 10.11.

## Write code for them

- **Use C++17 without compiler extensions**, also in headers. The compiler for Windows XP supports nothing newer in full.
- **Don't use `std::filesystem` in a plug-in**: macOS has it since 10.15. For a UTF-8 path, use `fopenUTF8` from `WDL/win32_utf8.h`, which is plain `fopen` outside Windows. On Windows, build `win32_utf8.c`, too. Tests can use it, since they are not released.
- **Don't rely on infinity or NaN**: compare with a finite limit instead of calling `isfinite` or `isnan`. The preset `asan` also finds divisions by zero.
- **Use a static in a function first on the main thread** when other threads use it, too. The XP build has `/Zc:threadSafeInit-`, since XP doesn't set up the thread-local data for safe statics in a DLL that is loaded later. This includes statics in libraries.
- **Don't call a Windows function that is newer than XP.** The CI finds it with [check-xp-imports.py](../ci/check-xp-imports.py). The Windows SDK for XP also lacks newer constants, such as `MOUSEEVENTF_HWHEEL` and `WM_MOUSEHWHEEL`: define those yourself, and expect XP to ignore them. The newest compilers add such functions by themselves, so their builds don't load on XP, and the one of ReaBlink not even on Windows 7.
- **A function that macOS 10.9 lacks is a linker error**, since the build links with the libraries of its SDK. Look up a newer one with `dlsym` at run time, as ReaKlik does for a permission.
- **The CI checks that a Linux plug-in needs nothing newer than Ubuntu 18.04**, and names the function otherwise. Avoid it, or add it to [old_linux.cpp](../src/old_linux.cpp) when it is a template of the C++ library.

## Test on them

A build that loads on a new system proves little. Run each extension in REAPER on the old ones before a release. The 32-bit files are enough: when one loads, take the 64-bit one as working.

Windows XP, in WSL or on Linux with KVM:

```sh
7z x reaper786-install.exe -oreaper-x86
common/reaper-tests/old-systems/run-in-xp.sh xp.qcow2 reaper-x86 reaper_reablink-x86.dll src/reablink_test.lua
```

- Install XP in QEMU with your own licence, with `-machine pc -cpu core2duo` and an IDE disk. The script tells what has to be in its startup folder.
- Run it once with `none` instead of a plug-in, which has to fail. Otherwise the test proves nothing.
- For an extension without tests of its own, use [smoke_test.lua](../reaper-tests/smoke_test.lua), which checks that its actions or functions exist.
- A disk from QEMU stops in Hyper-V with the blue screen `0x7B`, until the registry of XP knows the disk controller `pci#ven_8086&dev_7111`.

macOS 10.13 is the oldest that [OSX-KVM](https://github.com/kholia/OSX-KVM) installs, and i386 programs run only up to 10.14. Apple's licence allows macOS in a virtual machine only on Apple hardware.

- It needs an older USB controller, `-device usb-ehci`, and the network card `e1000-82545em`.
- Its installer doesn't reach Apple's server by itself. Set the address in its Terminal first:

  ```sh
  nvram IASUCatalogURL="http://swscan.apple.com/content/catalogs/others/index-10.13-10.12-10.11-10.10-10.9-mountainlion-lion-snowleopard-leopard.merged-1.sucatalog"
  ```

- Then run [run-reaper-tests.sh](../reaper-tests/run-reaper-tests.sh) in it over SSH, with `REAPER_DIR` for the REAPER of the architecture.

Ubuntu 18.04 runs in a container, with the REAPER of your computer:

```sh
docker run --rm -v "$PWD:/plugin:ro" -v /opt/REAPER:/opt/REAPER:ro -w /plugin ubuntu:18.04 bash -c '
  apt-get update && apt-get install -y --no-install-recommends xvfb xauth procps libgtk-3-0 libasound2 libstdc++6
  ./run-reaper-tests.sh build/linux-old/reaper_reablink-x86_64.so'
```

## Tested so far

On 2 January 2027, with REAPER 7.86:

| | XP SP3 (x86), XP x64 SP2 | macOS 10.13 (i386, x86_64) |
| --- | --- | --- |
| ReaBlink | its own tests | its own tests |
| ReaLlm | loads, REAPER quits | loads; some of its own tests, x86_64 |
| ReaFab, ReaMCULive, ReaSolotus | load, REAPER quits | load |
| ReaKlik | loads, clicks and scrolls, REAPER quits | loads; clicks with the permission are not tested |
| ReaChordSlop | x86: loads and draws its window, REAPER quits | loads |

- ReaBlink on XP x86 and LinkHut on Linux find each other over a network, and follow each other's tempo. XP's firewall was off.
- In Hyper-V, that XP sent to Link programs on the host but didn't answer them. The cause is unknown; the same disk works in QEMU.
- On Ubuntu 18.04 and 26.04, ReaBlink passes its own tests, and ReaMCULive and ReaChordSlop load in REAPER. The i686 files of the three load there without REAPER. The others needed nothing newer than 18.04 before, and load there, too.

Not run: Linux on ARM, macOS 10.9 to 10.12, macOS 11 on arm64, and Windows Vista to 8.1.
