# [Visual Studio Code](https://code.visualstudio.com/) + [CMake](https://cmake.org/) based cross-platform template for developing a [REAPER](https://www.reaper.fm/) [Plug-in Extension](https://www.reaper.fm/sdk/plugin/plugin.php)

A template for REAPER Plug-in Extension development using Visual Studio Code and CMake with presets. Developed and tested on Windows, macOS, and Linux.

## Requirements

### Windows

Install [Visual Studio](https://visualstudio.microsoft.com/vs/features/cplusplus/) with at least these components:

- C++ CMake tools for Windows
- Windows 10/11 SDK

### macOS

Install [Homebrew](https://brew.sh/) (also installs Xcode Command Line Tools), then:

```sh
brew install clang-format cmake gersemi git ninja
```

### Linux

```sh
sudo apt install build-essential gdb git ninja-build pipx
pipx install cmake
```

CMake comes from `pipx` because Ubuntu 24.04 and older have one that is too old; the project needs 3.31 or later. `clang-tidy`, `clang-format` and `gersemi` are used when they are installed.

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

### `src/*.cpp` and `src/*.h`

- Source code
- `main.cpp` imports the REAPER API functions that the plug-in uses. Add each new one to the list in `LoadApi()`. This prints the ones that are missing there:

  ```sh
  bash tools/reaperapi-funcs.sh build/<preset>/_deps/reaper-sdk-src/sdk/reaper_plugin_functions.h src
  ```

- `*_test.cpp` are the unit tests. They run the plug-in in a fake REAPER, `src/testing/fake_reaper.cpp`, which needs the functions that you add, too.

### `third_party/`

- Code from other projects, under its own license

## First steps

- Build with `CMake: Build` or `F7`. The plugin is installed to your REAPER `UserPlugins` folder automatically after each build. Quit REAPER before you build again: Windows doesn't let a build replace a plug-in that is in use.
- Start REAPER - the action (`MyUsername: MyPlugin`) should be available in the Action List (`?`).
- Triggering the action should print `hello, world` to the REAPER console again and again, until you trigger it once more. Set `RUN_ON_TIMER` in `my_plugin.h` to `false` to print it once per trigger.
- Run the tests with `CMake: Run Tests`.
- Switch between Debug and Release with `CMake: Select Build Preset` on Windows, and with `CMake: Select Configure Preset` on macOS and Linux.
- Debug with `F5`. On first launch, select the configuration for your system, and if REAPER is somewhere else, set its path as `"program"` in `launch.json`.
- [VSCode C++ docs](https://code.visualstudio.com/docs/languages/cpp#_tutorials), [Microsoft C++ docs](https://docs.microsoft.com/en-us/cpp/cpp/), and the [REAPER Developer Forum](https://forum.cockos.com/forumdisplay.php?f=3) are useful resources.

## Supported systems

GitHub Actions builds the plug-in for these systems. The binaries need no extra runtime.

| System | Architectures | Oldest version |
| --- | --- | --- |
| Windows | x64, x86, ARM64EC | as REAPER; the Visual C++ runtime is inside the DLL |
| macOS | arm64, x86_64 | 11.0 |
| Linux | x86_64, i686, armv7l, aarch64 | Ubuntu 20.04 or another with glibc 2.31 |

A build on your own Linux needs a system at least as new as yours.

## Make it your own

Change these, since REAPER, ReaScript and the installers tell plug-ins apart by them:

- The project name in `CMakeLists.txt`. It is also a C++ namespace, so use only letters, digits and `_`.
- `PROJECT_VENDOR` in `cmake/prepare.cmake`
- `API_ID` in `src/my_plugin.cpp`, the prefix of your ReaScript functions
- The names, addresses and the identifier at the top of `cmake/packaging.cmake`

## Features

- **CMake presets**: configure/build presets for Windows, macOS, and Linux
- **Dependency fetching**: WDL and reaper-sdk are fetched with `FetchContent` during configure
- **Version and build metadata**: `prepare.cmake` reads version from git tags and records commit/branch in `config.h`, at every configure
- **Install step for REAPER**: build output is copied to REAPER `UserPlugins` after build
- **Tests**: unit tests use GoogleTest with CTest
- **Benchmarks**: Google Benchmark target with JSON output for CI artifact upload and performance tracking over time; off by default, turn it on with `-DENABLE_BENCHMARK_TESTS=ON`
- **Packaging**: CPack config for `.exe` (Windows), `.pkg` (macOS), and `.deb` (Linux) installers; the `.deb` expects REAPER in `/opt/REAPER`
- **CI workflows**: GitHub Actions build matrix, tests, sanitizers, clang-tidy, and formatting checks (clang-format, gersemi)
- **Release workflow**: `release.yml` creates version tags with semantic-release and uploads draft release artifacts
- **Formatting**: `.clang-format` config and CI checks
- **Static analysis**: `.clang-tidy` config with CMake integration
- **Git hook**: `.githooks/pre-commit` formats the staged files with `clang-format` and `gersemi` before a commit; configuring the project turns it on
- **Dependency updates**: Dependabot updates GitHub Actions dependencies
- **Signing/notarization**: code signing on Windows in GitHub Actions, and code signing and notarization on macOS with your own certificates; GitHub Actions has no step yet that imports a macOS certificate, so its macOS packages are not notarized
- **Reusable project template**: REAPER-specific logic is isolated in `cmake/reaper-plugin.cmake`. For another kind of project, remove that include and the install step at the end of `CMakeLists.txt`, use `add_executable(${PROJECT_NAME})`, and adapt `cmake/tests.cmake`, which builds `main.cpp` into the tests, the install rules, `cmake/packaging.cmake`, and the workflows.

![image](https://i.imgur.com/N4LuyFV.gif)
