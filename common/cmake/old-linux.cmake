# Include this after the target ${PROJECT_NAME}_lib exists. It does nothing without OLD_LINUX_LIBS.

# The folder that ci/get-old-linux-libs.sh has filled: link with the system libraries of an older Ubuntu.
if(CMAKE_SYSTEM_NAME STREQUAL "Linux" AND DEFINED ENV{OLD_LINUX_LIBS})
    target_sources(${PROJECT_NAME}_lib PRIVATE "${CMAKE_CURRENT_LIST_DIR}/../src/old_linux.cpp")
    # These come before the libraries that the compiler adds, and the first one that has a function wins. Without
    # --no-as-needed, the linker drops a library before link-time optimization adds a call to it, such as to pow().
    string(APPEND CMAKE_CXX_STANDARD_LIBRARIES " -Wl,--push-state,--no-as-needed")
    foreach(
        _library
        IN
        ITEMS
            libpthread.so.0
            libdl.so.2
            librt.so.1
            libm.so.6
            libc.so.6
    )
        if(NOT EXISTS "$ENV{OLD_LINUX_LIBS}/${_library}")
            message(
                FATAL_ERROR
                "There is no ${_library} in \"$ENV{OLD_LINUX_LIBS}\". Run common/ci/get-old-linux-libs.sh, and set OLD_LINUX_LIBS to its folder."
            )
        endif()
        string(APPEND CMAKE_CXX_STANDARD_LIBRARIES " \"$ENV{OLD_LINUX_LIBS}/${_library}\"")
    endforeach()
    string(APPEND CMAKE_CXX_STANDARD_LIBRARIES " -Wl,--pop-state")
endif()
