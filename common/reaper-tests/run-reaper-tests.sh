#!/usr/bin/env bash
# Runs Lua tests of an extension in a throwaway REAPER, on Windows, macOS and Linux. An extension has a short
# run-reaper-tests.sh of its own, which calls this with its files.
#
# run-reaper-tests.sh <plug-in> --script <file.lua> [options]
#   --filter <Lua pattern>   only the tests whose names match
#   --window                 the tests that use windows, which need Windows; otherwise the others
#   --visible                show REAPER, to watch a test; then the real mouse can disturb it
#   --timeout <seconds>      for each REAPER; 60 by default
#   --each                   a new REAPER for each test, for tests that change more than their project
#   --jobs <number>          with --each, how many run at the same time
#   --copy <file> <folder>   put a file into this folder of the resource path, such as Effects
#   --ini <line>             add a line to the section [REAPER] of reaper.ini
#   --vst                    keep the VST effects of Cockos
#   --define-window <name> <title> <control>   a window that the tests use; see reaper_test_host.cpp
#
# REAPER_DIR is the folder of the installed REAPER, if it isn't the usual one.
#
# The script gets these environment variables. Only the first three matter without windows:
#   REAPER_TEST_RESULT    the file to write at the end, with a line "PASS <name>" or "FAIL <name>: <reason>" for each test.
#                         While it runs, it can write what it does to <that file>.progress.
#   REAPER_TEST_FILTER    the Lua pattern
#   REAPER_TEST_LIST      1 for --each: write only the names of the tests to the result
#   REAPER_TEST_WINDOW    1 for --window, otherwise 0
#   REAPER_TEST_COMMAND   the file for what the runner has to do in a window
#   REAPER_TEST_ANSWER    the file for the button of the next message box
set -euo pipefail

fail() {
    echo "error: $*" >&2
    exit 1
}

case "$(uname -s)" in
MINGW* | MSYS*) system=windows ;;
Darwin) system=macos ;;
*) system=linux ;;
esac

plugin='' script='' filter='' window=0 visible='' timeout=60 each='' jobs=1 vst=''
copies=() ini_lines=() window_options=()
while [ $# -gt 0 ]; do
    case "$1" in
    --script) script="$2" && shift ;;
    --filter) filter="$2" && shift ;;
    --window) window=1 ;;
    --visible) visible=--visible ;;
    --timeout) timeout="$2" && shift ;;
    --each) each=1 ;;
    --jobs) jobs="$2" && shift ;;
    --copy) copies+=("$2" "$3") && shift 2 ;;
    --ini) ini_lines+=("$2") && shift ;;
    --vst) vst=1 ;;
    --define-window) window_options+=(--window "$2" "$3" "$4") && shift 3 ;;
    -*) fail "There is no option $1." ;;
    *) plugin="$1" ;;
    esac
    shift
done
[ -f "$plugin" ] || fail "There is no plug-in \"$plugin\". Build it first."
[ -f "$script" ] || fail "There is no script \"$script\"."
if [ "$window" = 1 ] && [ "$system" != windows ]; then
    fail "Tests that use windows run only on Windows."
fi
# A Windows program can't read the paths of Git Bash.
native() { if [ "$system" = windows ]; then cygpath -w "$1"; else echo "$1"; fi; }
script="$(native "$(cd "$(dirname "$script")" && pwd)/$(basename "$script")")"

case "$system" in
windows)
    reaper_dir="${REAPER_DIR:-/c/Program Files/REAPER (x64)}" reaper=reaper.exe
    host="$(dirname "$plugin")/reaper_test_host.exe"
    [ -f "$host" ] || fail "There is no $host. Set REAPER_TESTS in CMakeLists.txt, and build again."
    ;;
macos) reaper_dir="${REAPER_DIR:-/Applications/REAPER.app/Contents/MacOS}" reaper=REAPER ;;
linux) reaper_dir="${REAPER_DIR:-/opt/REAPER}" reaper=reaper ;;
esac
[ -f "$reaper_dir/$reaper" ] || fail "There is no REAPER in \"$reaper_dir\". Set REAPER_DIR."

# Cleanup ------------------------------------------------------------------------------------------

temp="${TMPDIR:-/tmp}"
root="${temp%/}/reaper-tests-$$"

# On Windows, reaper_test_host ends REAPER itself, also when it is killed.
end_reaper_of() { [ "$system" = windows ] || pkill -KILL -f -- "-cfgfile $1/" || true; }

# What a run that was killed left behind: the folder has its process id in the name.
for folder in "${temp%/}"/reaper-tests-*; do
    if [ -d "$folder" ] && ! kill -0 "${folder##*-}" 2>/dev/null; then
        end_reaper_of "$folder"
        rm -rf "$folder" 2>/dev/null || true # Another run can be faster.
    fi
done

clean_up() {
    trap - EXIT INT TERM
    local children
    children="$(jobs -p)"
    # shellcheck disable=SC2086 # one word for each process
    [ -z "$children" ] || kill $children 2>/dev/null || true
    wait 2>/dev/null || true
    end_reaper_of "$root"
    rm -rf "$root"
}
trap clean_up EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# REAPER -------------------------------------------------------------------------------------------

# Writes the settings again for each start, since a test can change them. They avoid the first-run dialogs, and open no
# real audio device.
write_settings() {
    local folder="$1" path
    path="$(native "$folder")"
    {
        echo '[REAPER]'
        echo 'verchk=0'
        echo 'audiocloseinactive=0'
        echo 'vstfullstate=49989'
        [ ${#ini_lines[@]} -eq 0 ] || printf '%s\n' "${ini_lines[@]}"
        case "$system" in
        windows)
            printf '%s\\no-plugins\n' "vstpath64=$path" "clap_path_win64=$path" "lv2path_win64=$path"
            echo '[audioconfig]'
            echo 'mode=4' # Dummy Audio
            echo 'dummy_srate=48000'
            echo 'dummy_blocksize=512'
            ;;
        macos)
            echo "vstpath_arm64=$path/no-plugins"
            echo "vstpath64=$path/no-plugins"
            echo "clap_path_macos-aarch64=$path/no-plugins"
            echo "lv2path_mac=$path/no-plugins"
            echo 'coreaudioindevnew=<none>'
            echo 'coreaudiooutdevnew=<none>'
            echo 'coreaudiobs=512'
            ;;
        linux)
            echo "vstpath=$path/no-plugins"
            echo "clap_path_linux-x86_64=$path/no-plugins"
            echo "lv2path_linux=$path/no-plugins"
            echo 'linux_audio_mode=2' # Dummy Audio
            ;;
        esac
    } >"$folder/reaper.ini"
    rm -f "$folder/reaper-hwoutfx.ini" "$folder"/result.txt*
}

# The folder of reaper.ini is the resource path.
make_folder() {
    local folder="$1" i
    mkdir -p "$folder/UserPlugins" "$folder/no-plugins" "$folder/Effects"
    if [ "$system" = windows ]; then
        # Without InstallData: REAPER would copy its 2000 themes, effects and scripts again.
        cp "$reaper_dir/reaper.exe" "$folder"
        cp -R "$reaper_dir/Plugins" "$folder"
        [ -n "$vst" ] || rm -rf "$folder/Plugins/FX"
    fi
    cp "$plugin" "$folder/UserPlugins"
    for ((i = 0; i < ${#copies[@]}; i += 2)); do
        mkdir -p "$folder/${copies[i + 1]}"
        cp "${copies[i]}" "$folder/${copies[i + 1]}"
    done
}

# Runs the script in a folder until there is a result. Afterwards, REAPER has ended.
run_reaper() {
    local folder="$1" child=0 status=0 deadline
    local arguments=(-newinst -nosplash -cfgfile "$(native "$folder/reaper.ini")" "$script")
    write_settings "$folder"
    REAPER_TEST_RESULT="$(native "$folder/result.txt")"
    REAPER_TEST_COMMAND="$(native "$folder/command.txt")"
    REAPER_TEST_ANSWER="$(native "$folder/answer.txt")"
    export REAPER_TEST_RESULT REAPER_TEST_COMMAND REAPER_TEST_ANSWER REAPER_TEST_FILTER REAPER_TEST_LIST
    export REAPER_TEST_WINDOW="$window"
    if [ "$system" = windows ]; then
        # In the background, since Bash handles a signal only after a program in the foreground has ended.
        "$host" --folder "$(native "$folder")" --timeout "$timeout" --owner "$(cat "/proc/$$/winpid")" $visible \
            ${window_options[@]+"${window_options[@]}"} -- "$(native "$folder/reaper.exe")" "${arguments[@]}" &
        wait $! || status=$?
    else
        # HOME, since REAPER on Linux also scans the plug-ins in it.
        if [ "$system" = macos ]; then
            "$reaper_dir/$reaper" "${arguments[@]}" >"$folder/log.txt" 2>&1 &
        elif [ -n "$visible" ]; then
            HOME="$folder" "$reaper_dir/$reaper" "${arguments[@]}" >"$folder/log.txt" 2>&1 &
        else
            HOME="$folder" xvfb-run -a "$reaper_dir/$reaper" "${arguments[@]}" >"$folder/log.txt" 2>&1 &
        fi
        child=$!
        deadline=$((SECONDS + timeout))
        while [ ! -e "$folder/result.txt" ]; do
            if ! kill -0 "$child" 2>/dev/null; then
                echo "error: REAPER ended by itself" >&2
                tail -5 "$folder/log.txt" >&2
                status=1
                break
            elif [ "$SECONDS" -ge "$deadline" ]; then
                echo "error: REAPER wrote no result in $timeout s (a hang, a crash or an unexpected dialog)" >&2
                status=1
                break
            fi
            sleep 0.1
        done
        sleep 0.1 # REAPER may still write it.
        end_reaper_of "$folder"
        wait "$child" 2>/dev/null || true
    fi
    if [ "$status" -ne 0 ] && [ -f "$folder/result.txt.progress" ]; then
        cat "$folder/result.txt.progress" >&2
    fi
    return "$status"
}

# Tests --------------------------------------------------------------------------------------------

# Runs every n-th test of names.txt, each in a new REAPER, and writes their results to a file.
run_each() {
    local first="$1" folder="$root/$1" name
    make_folder "$folder"
    while IFS= read -r name; do
        REAPER_TEST_FILTER="^$name\$"
        if message="$(run_reaper "$folder" 2>&1)"; then
            # One line for each test, also when the last one has no end
            tr -d '\r' <"$folder/result.txt" | awk 1
        else
            echo "FAIL $name: $(tr '\n' ' ' <<<"$message")"
        fi
    done < <(awk -v first="$first" -v jobs="$jobs" 'NR % jobs == first' "$root/names.txt") >"$root/results-$first.txt"
}

mkdir -p "$root"
REAPER_TEST_FILTER="$filter" REAPER_TEST_LIST=''
if [ -n "$each" ]; then
    make_folder "$root/list"
    REAPER_TEST_LIST=1
    run_reaper "$root/list"
    tr -d '\r' <"$root/list/result.txt" | grep . >"$root/names.txt" || fail "No test matches \"$filter\"."
    REAPER_TEST_LIST=''
    workers=()
    for ((i = 0; i < jobs; i++)); do
        run_each "$i" &
        workers+=($!)
    done
    for worker in "${workers[@]}"; do
        wait "$worker"
    done
    cat "$root"/results-*.txt | sort -k 2 >"$root/results.txt"
    # So that no test is lost without a word
    sed 's/^[A-Z]* //; s/:.*//' "$root/results.txt" | LC_ALL=C sort >"$root/done.txt"
    LC_ALL=C sort "$root/names.txt" | cmp -s - "$root/done.txt" || {
        cat "$root/results.txt" >&2
        fail "Not every test has one result."
    }
else
    make_folder "$root/all"
    run_reaper "$root/all"
    cp "$root/all/result.txt" "$root/results.txt"
fi

tr -d '\r' <"$root/results.txt" | grep . >"$root/shown.txt" || fail "No test matches \"$filter\"."
cat "$root/shown.txt"
count="$(wc -l <"$root/shown.txt" | tr -d ' ')"
passed="$(grep -c '^PASS' "$root/shown.txt" || true)"
echo "$passed of $count passed"
[ "$passed" -eq "$count" ]
