# Include this before project(). It updates common/, and sets _version for project().
include_guard(GLOBAL)

find_package(Git REQUIRED)

option(REAPER_COMMON_UPDATE "Move the submodule common/ to the latest commit of its main branch" ON)

# Runs git in common/. The result is empty after an error, and REAPER_COMMON_GIT_FAILED tells so.
function(reaper_common_git output)
    execute_process(
        COMMAND
            ${GIT_EXECUTABLE} ${ARGN}
        WORKING_DIRECTORY "${CMAKE_CURRENT_FUNCTION_LIST_DIR}/.."
        OUTPUT_VARIABLE _text
        RESULT_VARIABLE _result
        OUTPUT_STRIP_TRAILING_WHITESPACE
        ERROR_QUIET
    )
    if(_result)
        set(REAPER_COMMON_GIT_FAILED TRUE PARENT_SCOPE)
        set(${output} "" PARENT_SCOPE)
    else()
        set(REAPER_COMMON_GIT_FAILED FALSE PARENT_SCOPE)
        set(${output} "${_text}" PARENT_SCOPE)
    endif()
endfunction()

# The work of someone who changes common/ itself stays as it is: a branch, changed files, or commits that main lacks.
function(reaper_common_update)
    reaper_common_git(_branch symbolic-ref --quiet HEAD)
    reaper_common_git(_changes status --porcelain)
    if(_branch OR _changes)
        message(STATUS "common/ is not updated, since it has a branch or changed files.")
        return()
    endif()
    reaper_common_git(_ignored fetch --quiet origin main)
    if(REAPER_COMMON_GIT_FAILED)
        message(WARNING "common/ is not updated, since its repository can't be reached.")
        return()
    endif()
    reaper_common_git(_ignored merge-base --is-ancestor HEAD FETCH_HEAD)
    if(REAPER_COMMON_GIT_FAILED)
        message(STATUS "common/ is not updated, since it has commits that its main branch lacks.")
        return()
    endif()
    reaper_common_git(_ignored checkout --quiet --detach FETCH_HEAD)
    if(REAPER_COMMON_GIT_FAILED)
        message(FATAL_ERROR "common/ can't be moved to the latest commit of its main branch.")
    endif()
endfunction()

# The template has plain files in common/ instead of a submodule.
if(EXISTS "${CMAKE_CURRENT_LIST_DIR}/../.git")
    if(REAPER_COMMON_UPDATE)
        reaper_common_update()
    endif()
    # It follows a branch, so the log has to tell what a build contains.
    reaper_common_git(_common_commit log -1 --format=%H)
    message(STATUS "reaper-common commit: ${_common_commit}")
endif()

# A file of its own, so that it is already the updated one.
include("${CMAKE_CURRENT_LIST_DIR}/version.cmake")
