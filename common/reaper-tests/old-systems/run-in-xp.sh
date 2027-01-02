#!/usr/bin/env bash
# Runs the Lua tests of an extension with a REAPER in a virtual Windows XP. Needs Linux with KVM, QEMU and xorriso.
#
#   run-in-xp.sh <disk image> <folder of REAPER> <plug-in or "none"> <file.lua> [Lua pattern]
#
# The disk image has an installed XP that logs in by itself, and runs \run.bat of the CD in its startup folder:
#   if exist D:\run.bat call D:\run.bat
# It stays unchanged. Afterwards, the script closes REAPER, which has to end. The folder of REAPER is the unpacked installer, such as from "7z x reaper786-install.exe".
# The script gets the variables REAPER_TEST_RESULT and REAPER_TEST_FILTER, as in run-reaper-tests.sh.
# TIMEOUT is the time in seconds for all of it, 180 by default. KEEP names a folder for a screenshot after a timeout.
set -euo pipefail

fail() {
    echo "error: $*" >&2
    exit 1
}

(($# >= 4)) || fail "usage: run-in-xp.sh <disk image> <folder of REAPER> <plug-in or none> <file.lua> [Lua pattern]"
disk="$(realpath "$1")" reaper="$2" plugin="$3" script="$4" filter="${5:-}"
[ -f "$reaper/reaper.exe" ] || fail "There is no REAPER in $reaper."
[ "$plugin" = none ] || [ -f "$plugin" ] || fail "There is no plug-in $plugin."

work="$(mktemp -d)"
clean_up() {
    [ ! -f "$work/qemu.pid" ] || kill "$(cat "$work/qemu.pid")" 2>/dev/null || true
    rm -rf "$work"
}
trap clean_up EXIT

# The CD ------------------------------------------------------------------------------------------

files="$work/cd/reaper"
mkdir -p "$files/UserPlugins" "$files/no-plugins"
cp "$reaper/reaper.exe" "$files"
cp -R "$reaper/Plugins" "$files"
rm -rf "$files/Plugins/FX"
[ "$plugin" = none ] || cp "$plugin" "$files/UserPlugins"
cp "$script" "$files/test.lua"
# As in run-reaper-tests.sh. The x86 version has "vstpath" without a number.
printf '%s\r\n' '[REAPER]' 'verchk=0' 'undomaxmem=0' 'audiocloseinactive=0' 'vstfullstate=49989' \
    'vstpath=C:\test\no-plugins' 'vstpath64=C:\test\no-plugins' 'clap_path_win32=C:\test\no-plugins' \
    'clap_path_win64=C:\test\no-plugins' 'lv2path_win32=C:\test\no-plugins' 'lv2path_win64=C:\test\no-plugins' \
    '[audioconfig]' 'mode=4' 'dummy_srate=48000' 'dummy_blocksize=512' >"$files/reaper.ini"
# XP ends it with "shutdown"; the serial port has everything that the host needs.
sed 's/$/\r/' >"$work/cd/run.bat" <<BAT
@echo off
mode COM1: BAUD=115200 PARITY=n DATA=8 STOP=1 >nul
xcopy /e /i /q /y /r "%~dp0reaper" C:\\test >nul
attrib -r C:\\test\\*.* /s
ver >COM1
set "REAPER_TEST_RESULT=C:\\test\\result.txt"
set "REAPER_TEST_FILTER=$filter"
start "" C:\\test\\reaper.exe -newinst -nosplash -cfgfile C:\\test\\reaper.ini C:\\test\\test.lua
:wait
ping -n 2 127.0.0.1 >nul
if not exist C:\\test\\result.txt goto wait
ping -n 2 127.0.0.1 >nul
type C:\\test\\result.txt >COM1
taskkill /im reaper.exe >nul
set tries=0
:quit
ping -n 2 127.0.0.1 >nul
tasklist | find /i "reaper.exe" >nul
if errorlevel 1 goto ended
set /a tries+=1
if %tries% lss 10 goto quit
echo FAIL reaper_quits: REAPER still runs after 10 s (a hang, or a crash report)>COM1
goto end
:ended
echo PASS reaper_quits>COM1
:end
echo END>COM1
shutdown -s -t 0
BAT
xorriso -as mkisofs -quiet -J -joliet-long -r -V TEST -o "$work/cd.iso" "$work/cd"

# The run -----------------------------------------------------------------------------------------

qemu-img create -q -f qcow2 -b "$disk" -F qcow2 "$work/disk.qcow2"
qemu-system-x86_64 -name xp-test -machine pc,accel=kvm -cpu core2duo -smp 1 -m 1024 -rtc base=localtime -vga std \
    -netdev user,id=net,restrict=on -device rtl8139,netdev=net -usb -device usb-tablet \
    -drive "file=$work/disk.qcow2,format=qcow2,if=ide,index=0" -drive "file=$work/cd.iso,media=cdrom,if=ide,index=2" \
    -serial "file:$work/serial.txt" -qmp "unix:$work/qmp.sock,server=on,wait=off" -display none \
    -pidfile "$work/qemu.pid" -daemonize 2>/dev/null

deadline=$((SECONDS + ${TIMEOUT:-180}))
until grep -q '^END' "$work/serial.txt"; do
    if [ "$SECONDS" -ge "$deadline" ]; then
        if [ -n "${KEEP:-}" ]; then
            mkdir -p "$KEEP"
            printf '%s\n' '{"execute":"qmp_capabilities"}' \
                "{\"execute\":\"screendump\",\"arguments\":{\"filename\":\"$KEEP/screen.png\",\"format\":\"png\"}}" |
                socat -t 3 - "UNIX-CONNECT:$work/qmp.sock" >/dev/null || true
        fi
        tr -d '\r' <"$work/serial.txt" >&2
        fail "XP wrote no result in ${TIMEOUT:-180} s (a hang, a crash or an unexpected dialog)"
    fi
    sleep 1
done
result="$(tr -d '\r' <"$work/serial.txt" | grep -v '^END' | grep .)"
echo "$result"
grep -q '^PASS' <<<"$result" && ! grep -q '^FAIL' <<<"$result"
