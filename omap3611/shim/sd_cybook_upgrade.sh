#!/bin/sh
# Rescue + diagnostics hook for Cybook Odyssey HD FrontLight (CYBOY3F, OMAP3611).
# Put on the ROOT of a FAT32 microSD card as "cybook_upgrade".
# ebrmain runs /mnt/sd/cybook_upgrade at boot (as root) and removes it.

LOG=/mnt/fat/hook_diag.log
grep -q ' /mnt/fat ' /proc/mounts 2>/dev/null || mount /mnt/fat >/dev/null 2>&1

exec >>"$LOG" 2>&1
echo "==== $(date) hook start"
echo "proc/device: $(cat /proc/device 2>/dev/null)"
echo "cmdline: $(cat /proc/cmdline 2>/dev/null)"

# back to the stock reader for this boot
if [ -d /mnt/fat/koreader ]; then
    : > /mnt/fat/koreader/.disabled
    echo "wrote /mnt/fat/koreader/.disabled"
fi

echo "== ps =="
ps w
echo "== /dev/input =="
ls -l /dev/input/
for e in 0 1 2 3 4 5; do
    printf "event%s: " "$e"
    cat "/sys/class/input/event$e/device/name" 2>/dev/null
    echo
done
echo "== /proc/bus/input/devices =="
cat /proc/bus/input/devices 2>/dev/null | head -80

sync
echo "==== $(date) hook done"
exit 0
