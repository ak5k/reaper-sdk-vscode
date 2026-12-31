include_guard(GLOBAL)
include(FetchContent)

# ── Project metadata ─────────────────────────────────────────────────────────

set(PROJECT_VENDOR "MyUsername")
set(_version "0.0.0")

set(PROJECT_VERSION_BUILD 0)
set(PROJECT_VERSION_COMMIT "unknown")
set(PROJECT_VERSION_BRANCH "unknown")
set(PROJECT_VERSION_TWEAK "0")

find_package(Git REQUIRED)

# ── Version from git tags ────────────────────────────────────────────────────
# Reads the latest tag that this commit contains: v1.2.3, or v1.2.3-branch.4 for a
# prerelease, whose number becomes the tweak version. Without tags, as in a shallow
# clone, the version is 0.0.0.

execute_process(
    COMMAND ${GIT_EXECUTABLE} describe --tags --abbrev=0 --match "v[0-9]*"
    WORKING_DIRECTORY ${CMAKE_SOURCE_DIR}
    OUTPUT_VARIABLE _git_tag
    OUTPUT_STRIP_TRAILING_WHITESPACE
    ERROR_QUIET
)
if(_git_tag MATCHES "^v([0-9]+\\.[0-9]+\\.[0-9]+)(-.*\\.([0-9]+))?$")
    set(_version "${CMAKE_MATCH_1}")
    if(CMAKE_MATCH_3)
        set(PROJECT_VERSION_TWEAK "${CMAKE_MATCH_3}")
    endif()
endif()
set(_version "${_version}.${PROJECT_VERSION_TWEAK}")

if(DEFINED ENV{GITHUB_RUN_NUMBER} AND NOT "$ENV{GITHUB_RUN_NUMBER}" STREQUAL "")
    set(PROJECT_VERSION_BUILD "$ENV{GITHUB_RUN_NUMBER}")
endif()

# Not GITHUB_SHA, which is another commit when a workflow checks out a tag.
execute_process(
    COMMAND ${GIT_EXECUTABLE} rev-parse HEAD
    WORKING_DIRECTORY ${CMAKE_SOURCE_DIR}
    OUTPUT_VARIABLE _git_head_commit
    OUTPUT_STRIP_TRAILING_WHITESPACE
    ERROR_QUIET
)
if(NOT "${_git_head_commit}" STREQUAL "")
    set(PROJECT_VERSION_COMMIT "${_git_head_commit}")
endif()

if(DEFINED ENV{GITHUB_REF_NAME} AND NOT "$ENV{GITHUB_REF_NAME}" STREQUAL "")
    set(PROJECT_VERSION_BRANCH "$ENV{GITHUB_REF_NAME}")
else()
    execute_process(
        COMMAND ${GIT_EXECUTABLE} rev-parse --abbrev-ref HEAD
        WORKING_DIRECTORY ${CMAKE_SOURCE_DIR}
        OUTPUT_VARIABLE _git_branch
        OUTPUT_STRIP_TRAILING_WHITESPACE
        ERROR_QUIET
    )
    if(NOT "${_git_branch}" STREQUAL "")
        set(PROJECT_VERSION_BRANCH "${_git_branch}")
    endif()
endif()

# ── Git remotes ──────────────────────────────────────────────────────────────

execute_process(
    COMMAND ${GIT_EXECUTABLE} remote get-url upstream
    WORKING_DIRECTORY ${CMAKE_SOURCE_DIR}
    OUTPUT_VARIABLE _upstream_url
    OUTPUT_STRIP_TRAILING_WHITESPACE
    ERROR_QUIET
    RESULT_VARIABLE _upstream_exists
)
if(_upstream_exists EQUAL 0 AND _upstream_url MATCHES "justinfrankel")
    execute_process(
        COMMAND ${GIT_EXECUTABLE} remote remove upstream
        WORKING_DIRECTORY ${CMAKE_SOURCE_DIR}
        OUTPUT_QUIET
        ERROR_QUIET
    )
endif()

# ── Git hooks ────────────────────────────────────────────────────────────────

if(
    EXISTS "${CMAKE_SOURCE_DIR}/.git"
    AND IS_DIRECTORY "${CMAKE_SOURCE_DIR}/.githooks"
)
    execute_process(
        COMMAND ${GIT_EXECUTABLE} config core.hooksPath .githooks
        WORKING_DIRECTORY ${CMAKE_SOURCE_DIR}
        OUTPUT_QUIET
        ERROR_QUIET
    )
endif()
