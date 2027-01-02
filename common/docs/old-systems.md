# Old systems

The extensions run on nearly all systems that REAPER or ReaPack supports. Only the age of the target matters, not that of the build tools: use the newest tools, and an older one only where the newest can't reach the target.

| Plug-in | Oldest system | Built with | Why not newer |
| --- | --- | --- | --- |
| Windows x86, x64 | XP SP3, XP x64 SP2 | Visual Studio 2022, toolset `v141_xp` | Visual Studio 2026 doesn't have this toolset |
| Windows arm64ec | 11 | newest Visual Studio | |
| macOS x86_64, i386 | 10.9 | Xcode 16.4, macOS 10.9 SDK, [macos-intel.cmake](../cmake/macos-intel.cmake) | Xcode 27 can't link i386 |
| macOS arm64 | 11.0 | Xcode 26 | Xcode 27 supports only macOS 12 and newer |
| Linux, 4 architectures | Ubuntu 20.04 (glibc 2.31) | its own GCC, in a container | a plug-in needs the glibc of its build or newer |

GitHub ends `macos-15` on 29 November 2027. x86_64 also builds with Xcode 27.3, but i386 then needs another way, or ends.

An extension with JUCE can't follow: JUCE needs Windows 10 1607 and macOS 10.11.

## Write code for them

- **Use C++17 without compiler extensions**, also in headers.
- **Don't use `std::filesystem` in a plug-in**: macOS has it since 10.15. For a UTF-8 path, use `fopenUTF8` from `WDL/win32_utf8.h`, which is plain `fopen` outside Windows. On Windows, build `win32_utf8.c`, too. Tests can use it, since they are not released.
- **Don't rely on infinity or NaN**: compare with a finite limit instead of calling `isfinite` or `isnan`. The preset `asan` also finds divisions by zero.
- **Use a static in a function first on the main thread** when other threads use it, too. The XP build has `/Zc:threadSafeInit-`, since XP doesn't set up the thread-local data for safe statics in a DLL that is loaded later. This includes statics in libraries.
- **Don't call a Windows function that is newer than XP.** The CI finds it with [check-xp-imports.py](../ci/check-xp-imports.py). The Windows SDK for XP also lacks newer constants, such as `MOUSEEVENTF_HWHEEL`: define those yourself, and expect XP to ignore them. The newest compilers add such functions by themselves, so their builds don't load on XP, and the one of ReaBlink not even on Windows 7.
- **A function that macOS 10.9 lacks is a linker error**, since the build links with the libraries of its SDK. Look up a newer one with `dlsym` at run time, as ReaKlik does for a permission.

## Test on them

A build that loads on a new system proves little. Run each extension in REAPER on the old ones before a release.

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

## Tested so far

On 2 January 2027, with REAPER 7.86:

| | XP SP3 (x86), XP x64 SP2 | macOS 10.13 |
| --- | --- | --- |
| ReaBlink | its own tests | its own tests, i386 and x86_64 |
| ReaLlm | loads, REAPER quits | some of its own tests, x86_64 |
| ReaFab, ReaMCULive, ReaSolotus | load, REAPER quits | load, x86_64 |
| ReaKlik | not yet | loads, x86_64; clicks with the permission are not tested |
| ReaChordSlop | not yet | loads, x86_64 |

- ReaBlink on XP x86 and LinkHut on Linux find each other over a network, and follow each other's tempo. XP's firewall was off.
- In Hyper-V, that XP sent to Link programs on the host but didn't answer them. The cause is unknown; the same disk works in QEMU.

Not run: macOS 10.9 to 10.12, macOS 11 on arm64, and Windows Vista to 8.1.
