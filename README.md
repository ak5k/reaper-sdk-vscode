# [Visual Studio Code](https://code.visualstudio.com/) + [CMake](https://cmake.org/) based cross-platform template for developing a [REAPER](https://www.reaper.fm/) [Plug-in Extension](https://www.reaper.fm/sdk/plugin/plugin.php)

A template for REAPER Plug-in Extension development using Visual Studio Code and CMake with presets. Developed and tested on Windows, macOS, and Linux.

## Requirements

### Windows

Install [Visual Studio](https://visualstudio.microsoft.com/vs/features/cplusplus/) 2026 or later with at least these components:

- C++ CMake tools for Windows
- Windows 10/11 SDK

### macOS

Install Xcode from the App Store and [Homebrew](https://brew.sh/), then:

```sh
brew install clang-format cmake gersemi git
```

### Linux

```sh
sudo apt install build-essential gdb git ninja-build pipx
pipx install cmake
```

CMake comes from `pipx` because Ubuntu 24.04 and older have one that is too old; the project needs 4.2 or later. `clang-tidy`, `clang-format` and `gersemi` are used when they are installed.

## Setup

1. Install [Visual Studio Code](https://code.visualstudio.com/) and [Git](https://git-scm.com/downloads).
2. Clone this repository:

   ```sh
   git clone https://github.com/your-username/your-plugin.git
   cd your-plugin
   ```

3. Install the [CMake Tools](https://marketplace.visualstudio.com/items?itemName=ms-vscode.cmake-tools) and [C/C++](https://marketplace.visualstudio.com/items?itemName=ms-vscode.cpptools) extensions:

   ```sh
   code --install-extension ms-vscode.cmake-tools
   code --install-extension ms-vscode.cpptools
   ```

4. Open the workspace: `code .`
5. CMake Tools will detect `CMakePresets.json` and prompt to select a configure preset - choose the one for your platform (e.g. **Windows x64 (Visual Studio)**).
6. Dependencies (WDL, reaper-sdk) are fetched automatically by CMake. Every configure updates them to the latest upstream commit, and prints which commit that is.

## Important files

### `CMakeLists.txt` and `cmake/*.cmake`

- Project configuration

### `common/`

- The build system, presets, git hook and clang-tidy rules. They are a copy of [reaper-common](https://github.com/ak5k/reaper-common), and so are the workflows `plugin-*.yml` and `release-*.yml`.
- Run `.github/sync-common.sh` to update them. It replaces them, so put your own changes elsewhere, or stop using the script.

### `src/*.cpp` and `src/*.h`

- Source code
- `main.cpp` imports the REAPER API functions that the plug-in uses. The build finds them in the sources, so there is no list to maintain.
- `*_test.cpp` are the unit tests. They run the plug-in in a fake REAPER, `src/testing/fake_reaper.cpp`, which needs the functions that you add, too.

## First steps

- Build with `CMake: Build` or `F7`. The plugin is installed to your REAPER `UserPlugins` folder automatically after each build. Quit REAPER before you build again: Windows doesn't let a build replace a plug-in that is in use.
- Start REAPER - the action (`MyUsername: MyPlugin`) should be available in the Action List (`?`).
- Triggering the action should print `hello, world` to the REAPER console again and again, until you trigger it once more. Set `RUN_ON_TIMER` in `my_plugin.h` to `false` to print it once per trigger.
- Run the tests with `CMake: Run Tests`.
- Switch between Debug and Release with `CMake: Select Build Preset` on Windows and macOS, and with `CMake: Select Configure Preset` on Linux.
- Debug with `F5`. On first launch, select the configuration for your system, and if REAPER is somewhere else, set its path as `"program"` in `launch.json`.
- [VSCode C++ docs](https://code.visualstudio.com/docs/languages/cpp#_tutorials), [Microsoft C++ docs](https://docs.microsoft.com/en-us/cpp/cpp/), and the [REAPER Developer Forum](https://forum.cockos.com/forumdisplay.php?f=3) are useful resources.

## Supported systems

GitHub Actions builds the plug-in for these systems. The binaries need no extra runtime.

| System | Architectures | Oldest version |
| --- | --- | --- |
| Windows | x64, x86 | XP; the Visual C++ runtime is inside the DLL |
| Windows | ARM64EC | 11 |
| macOS | arm64 | 11.0 |
| macOS | x86_64, i386 | 10.13, possibly older ones from 10.7 on |
| Linux | x86_64, i686, armv7l, aarch64 | Ubuntu 18.04 or another with glibc 2.27 |

A build on your own computer runs only on newer systems. [common/docs/old-systems.md](common/docs/old-systems.md) tells what code for old systems has to avoid, and how to test on them.

## Make it your own

Change these, since REAPER, ReaScript and the installers tell plug-ins apart by them:

- The project name in `CMakeLists.txt`. It is also a C++ namespace, so use only letters, digits and `_`.
- `PROJECT_VENDOR` in `CMakeLists.txt`
- `API_ID` in `src/my_plugin.cpp`, the prefix of your ReaScript functions
- The names, addresses and the identifier at the top of `cmake/packaging.cmake`

## Features

- **CMake presets**: configure/build presets for Windows, macOS, and Linux
- **Dependency fetching**: WDL and reaper-sdk are fetched with `FetchContent` during configure
- **Version and build metadata**: `common/cmake/version.cmake` reads the version from git tags and records commit/branch in `config.h`, at every configure
- **Install step for REAPER**: build output is copied to REAPER `UserPlugins` after build
- **Tests**: unit tests use GoogleTest with CTest
- **Benchmarks**: Google Benchmark target with JSON output for CI artifact upload and performance tracking over time; off by default, turn it on with `-DENABLE_BENCHMARK_TESTS=ON`
- **Packaging**: CPack config for `.exe` (Windows), `.pkg` (macOS), and `.deb` (Linux) installers; the `.deb` expects REAPER in `/opt/REAPER`
- **CI workflows**: GitHub Actions build matrix, tests, sanitizers, clang-tidy, and formatting checks (clang-format)
- **Release workflow**: `release.yml` creates version tags with semantic-release and uploads draft release artifacts
- **Formatting**: `.clang-format` config and CI checks
- **Static analysis**: clang-tidy with the rules in `common/.clang-tidy`; a `.clang-tidy` in the root of the project replaces them
- **Git hook**: `common/.githooks/pre-commit` formats the staged files with `clang-format` and `gersemi` before a commit; configuring the project turns it on
- **Dependency updates**: Dependabot updates GitHub Actions dependencies
- **Signing/notarization**: code signing on Windows in GitHub Actions, and code signing and notarization on macOS with your own certificates; GitHub Actions has no step yet that imports a macOS certificate, so its macOS packages are not notarized

![image](https://i.imgur.com/N4LuyFV.gif)
