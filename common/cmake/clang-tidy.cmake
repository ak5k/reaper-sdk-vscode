include_guard(GLOBAL)

option(CLANG_TIDY_ENABLE "Enable clang-tidy integration for project targets" ON)
find_program(
    CLANG_TIDY_PATH
    NAMES
        clang-tidy
    HINTS
        /opt/homebrew/opt/llvm/bin
        /usr/local/opt/llvm/bin
        /home/linuxbrew/.linuxbrew/opt/llvm/bin
        "C:/Program Files/LLVM/bin"
    DOC "Path to the clang-tidy executable"
)

function(enable_clang_tidy_for_targets)
    if(NOT CLANG_TIDY_ENABLE)
        return()
    endif()

    if(CMAKE_CXX_COMPILER_ID STREQUAL "MSVC")
        message(STATUS "Skipping clang-tidy when using MSVC compiler")
        return()
    endif()

    if(NOT CLANG_TIDY_PATH)
        message(STATUS "clang-tidy not found; skipping clang-tidy integration")
        return()
    endif()

    set(_clang_tidy_command "${CLANG_TIDY_PATH}")
    # It looks for a config only in the folders above a source file.
    if(NOT EXISTS "${CMAKE_SOURCE_DIR}/.clang-tidy")
        list(APPEND _clang_tidy_command "--config-file=${CMAKE_CURRENT_FUNCTION_LIST_DIR}/../.clang-tidy")
    endif()
    if(CLANG_TIDY_EXTRA_CHECKS)
        list(APPEND _clang_tidy_command "--checks=${CLANG_TIDY_EXTRA_CHECKS}")
    endif()
    if(WARNINGS_AS_ERRORS)
        list(APPEND _clang_tidy_command "--warnings-as-errors=*")
    endif()
    if(CMAKE_CXX_COMPILER_ID STREQUAL "GNU")
        # Clang doesn't know all warning flags of GCC.
        list(APPEND _clang_tidy_command "--extra-arg=-Wno-unknown-warning-option")
    endif()
    if(WIN32)
        # MSVC release flags (for example /GL) are not understood by clang-tidy's
        # compile simulation and can be reported as unused command-line arguments.
        string(APPEND _clang_tidy_command ";--extra-arg=-Wno-unused-command-line-argument")
    endif()

    foreach(target_name IN LISTS ARGN)
        if(TARGET ${target_name})
            set_target_properties(
                ${target_name}
                PROPERTIES
                    CXX_CLANG_TIDY
                        "${_clang_tidy_command}"
            )
        endif()
    endforeach()
endfunction()

# Not the tests: the paths through the macros of GoogleTest keep its analyzer busy for minutes.
if(PROJECT_NAME)
    cmake_language(
        DEFER
        CALL enable_clang_tidy_for_targets
        "${PROJECT_NAME}_lib"
        "${PROJECT_NAME}"
    )
endif()
