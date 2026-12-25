#!/bin/sh
### BEGIN INIT INFO
# Provides:          wifiauto
# Required-Start:    $local_fs
# Default-Start:     5
# Short-Description: Watchdog for stock Cybook Wi-Fi (assist only)
### END INIT INFO
#
# v5 (2026-12-24) — assist-only watchdog.
# The stock reader app owns the Wi-Fi stack (it starts wpa_supplicant in global
# mode when Wi-Fi is enabled from the UI). This script NEVER starts its own
# supplicant and NEVER reloads the wlan driver, so it cannot fight the UI.
# It only:
#   - kills any leftover own (-Dtiwlan) supplicant from older script versions
#   - when the stock supplicant is running but not associated: reassociate
#   - when associated but no IP: run udhcpc
# Wi-Fi stays off after boot until enabled in the UI (accepted behaviour).

PATH=/sbin:/usr/sbin:/bin:/usr/bin
LOG=/tmp/wifiauto.log
PIDFILE=/tmp/wifiauto.pid

log() { echo "$(date '+%Y-%m-%d %H:%M:%S') $*" >> "$LOG"; }

has_ip()   { ifconfig tiwlan0 2>/dev/null | grep -q 'inet addr:'; }
link_up()  { wpa_cli -i tiwlan0 status 2>/dev/null | grep -q 'wpa_state=COMPLETED'; }
stock_supp() { ps w 2>/dev/null | grep -q '[w]pa_supplicant -g'; }

kill_own_supp() {
    for p in $(pidof wpa_supplicant); do
        if grep -qa Dtiwlan /proc/$p/cmdline 2>/dev/null; then
            log "killing leftover own supplicant (pid $p)"
            kill "$p" 2>/dev/null
        fi
    done
}

dhcp() {
    log "link up without IP -> running udhcpc"
    /sbin/udhcpc -i tiwlan0 -t 5 -T 3 -n -q >> "$LOG" 2>&1
    has_ip && log "IP: $(ifconfig tiwlan0 | sed -n 's/.*inet addr:\([0-9.]*\).*/\1/p')"
}

loop() {
    log "watchdog started (v5 assist-only)"
    kill_own_supp
    state=""
    while true; do
        if stock_supp; then
            if link_up; then
                if has_ip; then
                    [ "$state" = "connected" ] || { log "connected: $(ifconfig tiwlan0 | sed -n 's/.*inet addr:\([0-9.]*\).*/\1/p')"; state="connected"; }
                else
                    [ "$state" = "nohcp" ] || { state="nohcp"; dhcp; }
                fi
            else
                if [ "$state" != "linking" ]; then
                    log "stock supplicant not associated -> reassociate"
                    state="linking"
                fi
                wpa_cli -i tiwlan0 reassociate >/dev/null 2>&1
            fi
        else
            if [ "$state" != "idle" ]; then log "stock supplicant not running (Wi-Fi off)"; state="idle"; fi
        fi
        sleep 10
    done
}

start() {
    if [ -f "$PIDFILE" ] && kill -0 "$(cat $PIDFILE)" 2>/dev/null; then
        echo "wifiauto already running ($(cat $PIDFILE))"; return 0
    fi
    : > "$LOG"
    nohup "$0" loop >/dev/null 2>&1 </dev/null &
    echo $! > "$PIDFILE"
    echo "wifiauto started, pid $(cat $PIDFILE)"
}

stop() {
    if [ -f "$PIDFILE" ]; then kill "$(cat $PIDFILE)" 2>/dev/null; rm -f "$PIDFILE"; fi
    log "watchdog stopped"
}

case "$1" in
    start)   start ;;
    stop)    stop ;;
    restart) stop; sleep 1; start ;;
    loop)    loop ;;
    status)
        if [ -f "$PIDFILE" ] && kill -0 "$(cat $PIDFILE)" 2>/dev/null; then
            echo "running pid $(cat $PIDFILE)"
        else
            echo "not running"
        fi
        ;;
    *) echo "Usage: $0 {start|stop|restart|status}"; exit 1 ;;
esac
