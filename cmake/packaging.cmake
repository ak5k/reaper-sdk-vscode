# ── Project-specific data ────────────────────────────────────────────────────
# Adapt these variables when reusing this file in another project.
#
# Release workflow:
#   1. cmake --build <dir>
#   2. cpack --config <dir>/CPackConfig.cmake   # produces signed .pkg / .exe / .deb
#   3. cmake --build <dir> --target notarize    # macOS only: notarize + staple
# Use the packages under CPACK_PACKAGE_DIRECTORY as release artifacts.
#
# macOS notarization credentials:
#   Store once locally:
#     xcrun notarytool store-credentials "notarytool-profile" \
#         --apple-id <email> --team-id <team-id> --password <app-specific-password>
#   Then configure: cmake -DNOTARIZE_KEYCHAIN_PROFILE=notarytool-profile ...
#   In CI, set repository secrets MACOS_NOTARIZATION_USERNAME,
#   MACOS_NOTARIZATION_TEAM_ID, MACOS_NOTARIZATION_PASSWORD and run
#   store-credentials as a setup step before building.
#
# Windows code signing:
#   Handled in the release workflow via the Azure Trusted Signing GitHub Action.
#   No local signing configuration is required.
#

set(_pkg_vendor "${PROJECT_VENDOR}")
set(_pkg_homepage "https://github.com/your-username/your-plugin")
set(_pkg_contact "https://github.com/your-username/your-plugin/issues")
set(_pkg_description_summary "A REAPER plug-in extension")
set(_pkg_description_long "A REAPER plug-in extension.")
set(_pkg_deb_maintainer "Your Name <https://github.com/your-username>")
set(_pkg_deb_section "sound")
# The installer asks for administrator rights. A user who has to enter the password of
# another account gets the plug-in in the profile of that account.
# NSIS: parent directory under CPACK_NSIS_INSTALL_ROOT that holds the payload.
set(_pkg_nsis_install_root "$PROFILE\\\\AppData\\\\Roaming")
set(_pkg_nsis_install_directory "REAPER")
# productbuild: relative install prefix (under the user's home directory).
set(_pkg_productbuild_install_prefix "Library/Application Support/REAPER")
set(_pkg_productbuild_identifier "io.github.your-username.your-plugin")
# TODO/FIXME: Set a Start Menu shortcut target (REAPER exe, folder, URL, …).
# When set, NSIS will create and delete the shortcut automatically.
# Leave empty to add no shortcut.
set(_pkg_nsis_shortcut_target "")
set(_pkg_nsis_shortcut_name "")

# ── Signing identity of the macOS package ────────────────────────────────────

if(APPLE AND CODESIGN_ALL_BINARIES)
    option(
        CODESIGN_REQUIRE_NOTARIZATION
        "Fail configuration unless code signing is configured with a Developer ID identity suitable for notarization."
        OFF
    )
    if(CODESIGN_REQUIRE_NOTARIZATION AND CODESIGN_IDENTITY STREQUAL "-")
        message(
            FATAL_ERROR
            "Apple notarization requires a Developer ID Application signing identity. Set CODESIGN_IDENTITY accordingly."
        )
    endif()

    set(CODESIGN_INSTALLER_IDENTITY
        "$ENV{CODESIGN_INSTALLER_IDENTITY}"
        CACHE STRING
        "macOS Developer ID Installer identity for signing .pkg files (productbuild)."
    )
    if(CODESIGN_INSTALLER_IDENTITY STREQUAL "")
        execute_process(
            COMMAND
                security find-identity -v -p basic
            OUTPUT_VARIABLE _keychain_identities
            OUTPUT_STRIP_TRAILING_WHITESPACE
            ERROR_QUIET
        )
        if(_keychain_identities MATCHES "\"(Developer ID Installer: [^\"]+)\"")
            set(CODESIGN_INSTALLER_IDENTITY
                "${CMAKE_MATCH_1}"
                CACHE STRING
                "macOS Developer ID Installer identity for signing .pkg files (productbuild)."
                FORCE
            )
        endif()
    endif()
endif()

# ── Common metadata ──────────────────────────────────────────────────────────

set(CPACK_PACKAGE_NAME "${PROJECT_NAME}")
set(CPACK_PACKAGE_VENDOR "${_pkg_vendor}")
set(CPACK_PACKAGE_VERSION "${PROJECT_VERSION}")
set(CPACK_PACKAGE_DESCRIPTION_SUMMARY "${_pkg_description_summary}")
set(CPACK_PACKAGE_HOMEPAGE_URL "${_pkg_homepage}")

# License and readme resources shown in installer UI.
configure_file("${CMAKE_SOURCE_DIR}/LICENSE" "${CMAKE_BINARY_DIR}/LICENSE.txt" COPYONLY)
configure_file("${CMAKE_SOURCE_DIR}/README.md" "${CMAKE_BINARY_DIR}/README.txt" COPYONLY)
set(CPACK_RESOURCE_FILE_LICENSE "${CMAKE_BINARY_DIR}/LICENSE.txt")
set(CPACK_RESOURCE_FILE_README "${CMAKE_BINARY_DIR}/README.txt")

# Package file name: <name>-<version>-<platform>-<arch>
if(WIN32)
    if(MSVC_CXX_ARCHITECTURE_ID)
        string(TOLOWER "${MSVC_CXX_ARCHITECTURE_ID}" _pkg_arch)
    else()
        string(TOLOWER "${CMAKE_SYSTEM_PROCESSOR}" _pkg_arch)
    endif()
    set(CPACK_SYSTEM_NAME "windows-${_pkg_arch}")
elseif(APPLE)
    if(CMAKE_OSX_ARCHITECTURES)
        list(JOIN CMAKE_OSX_ARCHITECTURES "-" _pkg_arch)
        string(TOLOWER "${_pkg_arch}" _pkg_arch)
    else()
        string(TOLOWER "${CMAKE_SYSTEM_PROCESSOR}" _pkg_arch)
    endif()
    set(CPACK_SYSTEM_NAME "macos-${_pkg_arch}")
else()
    string(TOLOWER "${CMAKE_SYSTEM_PROCESSOR}" _pkg_arch)
    set(CPACK_SYSTEM_NAME "linux-${_pkg_arch}")
endif()

set(_pkg_file_version "${PROJECT_VERSION_MAJOR}.${PROJECT_VERSION_MINOR}.${PROJECT_VERSION_PATCH}")
# Debian sorts the prerelease 1.2.3~4 before 1.2.3.
set(_pkg_deb_version "${_pkg_file_version}")
if(PROJECT_VERSION_TWEAK GREATER 0)
    string(APPEND _pkg_deb_version "~${PROJECT_VERSION_TWEAK}")
    string(APPEND _pkg_file_version ".${PROJECT_VERSION_TWEAK}")
endif()

set(CPACK_PACKAGE_FILE_NAME "${CPACK_PACKAGE_NAME}-${_pkg_file_version}-${CPACK_SYSTEM_NAME}")

set(CPACK_PACKAGE_DIRECTORY
    "${CMAKE_BINARY_DIR}/packages"
    CACHE PATH
    "Common output directory for CPack-generated packages"
)

set(CPACK_INCLUDE_TOPLEVEL_DIRECTORY OFF)
set(CPACK_STRIP_FILES OFF)

# productbuild needs component metadata in distribution.dist.
# Monolithic mode can produce an empty choices outline with no pkg-ref,
# yielding a tiny installer with no payload.
if(APPLE)
    set(CPACK_MONOLITHIC_INSTALL OFF)
    if(NOT DEFINED CPACK_COMPONENTS_ALL OR CPACK_COMPONENTS_ALL STREQUAL "")
        set(CPACK_COMPONENTS_ALL Unspecified)
    endif()
else()
    set(CPACK_MONOLITHIC_INSTALL ON)
endif()

# Generator selection.
if(WIN32)
    set(CPACK_GENERATOR "NSIS")
elseif(APPLE)
    set(CPACK_GENERATOR "productbuild")
else()
    set(CPACK_GENERATOR "DEB")
endif()

# ── NSIS (Windows) ──────────────────────────────────────────────────────────
if(WIN32)
    set(CPACK_NSIS_DISPLAY_NAME "${PROJECT_NAME}")
    set(CPACK_NSIS_PACKAGE_NAME "${PROJECT_NAME}")
    set(CPACK_NSIS_INSTALL_ROOT "${_pkg_nsis_install_root}")
    set(CPACK_PACKAGE_INSTALL_DIRECTORY "${_pkg_nsis_install_directory}")
    # By default both take the name of the install directory, which REAPER and every
    # other plug-in share. The installer would then uninstall those.
    set(CPACK_PACKAGE_INSTALL_REGISTRY_KEY "${_pkg_vendor} ${PROJECT_NAME}")
    set(CPACK_NSIS_UNINSTALL_NAME "Uninstall ${PROJECT_NAME}")
    set(CPACK_NSIS_COMPRESSOR "zlib")
    set(CPACK_NSIS_CONTACT "${_pkg_contact}")
    set(CPACK_NSIS_URL_INFO_ABOUT "${_pkg_homepage}")
    set(CPACK_NSIS_MENU_LINKS "")
    set(CPACK_NSIS_ENABLE_UNINSTALL_BEFORE_INSTALL ON)

    if(_pkg_nsis_shortcut_target)
        set(CPACK_NSIS_CREATE_ICONS_EXTRA
            "CreateShortcut '$SMPROGRAMS\\\\$STARTMENU_FOLDER\\\\${_pkg_nsis_shortcut_name}.lnk' '${_pkg_nsis_shortcut_target}'"
        )
        set(CPACK_NSIS_DELETE_ICONS_EXTRA "Delete '$SMPROGRAMS\\\\$STARTMENU_FOLDER\\\\${_pkg_nsis_shortcut_name}.lnk'")
    else()
        set(CPACK_NSIS_CREATE_ICONS_EXTRA "")
        set(CPACK_NSIS_DELETE_ICONS_EXTRA "")
    endif()
endif()

# ── productbuild (macOS) ─────────────────────────────────────────────────────
if(APPLE)
    set(CPACK_PRODUCTBUILD_IDENTIFIER "${_pkg_productbuild_identifier}")
    set(CPACK_PACKAGING_INSTALL_PREFIX "/${_pkg_productbuild_install_prefix}")
    # Install into the current user's domain only (no admin/root prompt).
    set(CPACK_PRODUCTBUILD_DOMAINS ON)
    set(CPACK_PRODUCTBUILD_DOMAINS_ANYWHERE OFF)
    set(CPACK_PRODUCTBUILD_DOMAINS_ROOT OFF)
    set(CPACK_PRODUCTBUILD_DOMAINS_USER ON)
    if(CODESIGN_INSTALLER_IDENTITY AND NOT CODESIGN_INSTALLER_IDENTITY STREQUAL "")
        set(CPACK_PRODUCTBUILD_IDENTITY_NAME "${CODESIGN_INSTALLER_IDENTITY}")
    endif()
endif()

# ── DEB (Linux) ──────────────────────────────────────────────────────────────
if(UNIX AND NOT APPLE)
    # A Debian package name can't contain an underscore.
    string(
        REPLACE "_"
        "-"
        CPACK_DEBIAN_PACKAGE_NAME
        "${PROJECT_NAME}"
    )
    string(TOLOWER "${CPACK_DEBIAN_PACKAGE_NAME}" CPACK_DEBIAN_PACKAGE_NAME)
    set(CPACK_DEBIAN_PACKAGE_VERSION "${_pkg_deb_version}")
    set(CPACK_DEBIAN_PACKAGE_MAINTAINER "${_pkg_deb_maintainer}")
    set(CPACK_DEBIAN_PACKAGE_SECTION "${_pkg_deb_section}")
    set(CPACK_DEBIAN_PACKAGE_PRIORITY "optional")
    set(CPACK_DEBIAN_PACKAGE_HOMEPAGE "${_pkg_homepage}")
    set(CPACK_DEBIAN_PACKAGE_DESCRIPTION "${_pkg_description_long}")
    # dpkg would name the architecture of the build machine.
    set(CPACK_DEBIAN_PACKAGE_ARCHITECTURE "${CMAKE_SYSTEM_PROCESSOR}")
    if(CMAKE_SYSTEM_PROCESSOR STREQUAL "x86_64")
        set(CPACK_DEBIAN_PACKAGE_ARCHITECTURE "amd64")
    elseif(CMAKE_SYSTEM_PROCESSOR STREQUAL "i686")
        set(CPACK_DEBIAN_PACKAGE_ARCHITECTURE "i386")
    elseif(CMAKE_SYSTEM_PROCESSOR STREQUAL "armv7l")
        set(CPACK_DEBIAN_PACKAGE_ARCHITECTURE "armhf")
    elseif(CMAKE_SYSTEM_PROCESSOR STREQUAL "aarch64")
        set(CPACK_DEBIAN_PACKAGE_ARCHITECTURE "arm64")
    endif()
    if(CMAKE_CROSSCOMPILING)
        # dpkg-shlibdeps finds only the libraries of the build machine. Add the
        # packages of other libraries that you link to.
        set(CPACK_DEBIAN_PACKAGE_DEPENDS "libc6, libgcc-s1, libstdc++6")
    else()
        set(CPACK_DEBIAN_PACKAGE_SHLIBDEPS ON)
    endif()

    # A package can't install into each user's UserPlugins directory, but REAPER also
    # loads plug-ins from the Plugins directory next to its executable.
    # TODO/FIXME: Change the prefix if REAPER is not in /opt/REAPER, the default of
    # its installer.
    set(CPACK_PACKAGING_INSTALL_PREFIX "/opt/REAPER")
    install(
        TARGETS
            ${PROJECT_NAME}
        LIBRARY
            DESTINATION "Plugins"
            COMPONENT deb
            EXCLUDE_FROM_ALL
    )
    set(CPACK_INSTALL_CMAKE_PROJECTS "${CMAKE_BINARY_DIR};${PROJECT_NAME};deb;/")
endif()

# CPack overwrites CPACK_PACKAGE_FILE_NAME with the source package name at the
# end of its script. Save the binary name before inclusion.
set(_binary_pkg_file_name "${CPACK_PACKAGE_FILE_NAME}")

# Use CMake's built-in CPack module explicitly to avoid accidentally loading
# a local cpack.cmake on case-insensitive filesystems.
include(${CMAKE_ROOT}/Modules/CPack.cmake)

# ── Notarize (macOS) ──────────────────────────────────────────────────────────
if(APPLE AND CODESIGN_INSTALLER_IDENTITY AND NOT CODESIGN_INSTALLER_IDENTITY STREQUAL "" AND NOT TARGET notarize)
    find_program(_xcrun_executable xcrun REQUIRED)

    set(_pkg_path "${CPACK_PACKAGE_DIRECTORY}/${_binary_pkg_file_name}.pkg")

    # notarytool credentials: prefer keychain profile, fall back to explicit
    # apple-id + team-id + app-specific password via environment.
    set(NOTARIZE_KEYCHAIN_PROFILE
        "$ENV{NOTARIZE_KEYCHAIN_PROFILE}"
        CACHE STRING
        "Keychain profile name for notarytool (xcrun notarytool store-credentials)."
    )

    if(NOTARIZE_KEYCHAIN_PROFILE)
        set(_notarize_credentials
            --keychain-profile
            "${NOTARIZE_KEYCHAIN_PROFILE}"
        )
    else()
        # Fallback: use explicit credentials from environment variables.
        # In CI, set these as repository secrets:
        #   MACOS_NOTARIZATION_USERNAME  — Apple ID email
        #   MACOS_NOTARIZATION_PASSWORD  — app-specific password
        #   MACOS_NOTARIZATION_TEAM_ID   — Apple Developer Team ID
        set(_notarize_credentials
            --apple-id
            "$ENV{MACOS_NOTARIZATION_USERNAME}"
            --team-id
            "$ENV{MACOS_NOTARIZATION_TEAM_ID}"
            --password
            "$ENV{MACOS_NOTARIZATION_PASSWORD}"
        )
    endif()

    add_custom_target(
        notarize
        COMMENT "Notarizing ${_binary_pkg_file_name}.pkg"
        COMMAND
            "${CMAKE_COMMAND}" -E echo "Submitting ${_pkg_path} to Apple notary service..."
        COMMAND
            "${_xcrun_executable}" notarytool submit "${_pkg_path}" ${_notarize_credentials} --wait
        COMMAND
            "${CMAKE_COMMAND}" -E echo "Stapling ticket to ${_pkg_path}..."
        COMMAND
            "${_xcrun_executable}" stapler staple "${_pkg_path}"
        VERBATIM
    )
endif()
