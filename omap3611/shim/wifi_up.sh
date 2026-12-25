#!/bin/sh
# Bring up Wi-Fi on the CYBOY3F-BK (OMAP3611) without the stock app: load the
# TI wlan driver, start wpa_supplicant with -Dtiwlan, get a DHCP lease.
# Used by the boot shim when KOReader is started instead of the stock reader.
#
# No network credentials are stored here. The SSID is:
#   - $WIFI_SSID (environment) or the first argument, if given; otherwise
#   - the highest-priority saved network (prio="...", preferring
#     connauto="1") from the stock Wi-Fi list /private/wconf/aplists.xml.
# The WPA passphrase is read from that same file at runtime and written to a
# 0600 /tmp/wpa_supplicant.conf.

PATH=/sbin:/usr/sbin:/bin:/usr/bin
LOG=/mnt/fat/wifi_up.log
APLIST=/private/wconf/aplists.xml
WPA_CONF=/tmp/wpa_supplicant.conf

[ -n "$1" ] && SSID="$1"

log() { echo "$(date '+%H:%M:%S') $*" >> "$LOG"; }

# one <ap ...> element per line
ap_lines() { sed 's/<ap /\n<ap /g' "$APLIST" 2>/dev/null | grep '^<ap '; }

pick_ap() {
    if [ -n "$SSID" ]; then
        ap_lines | grep -F "<ssid><![CDATA[$SSID]]></ssid>" | head -n 1
    else
        ap_lines | awk '
            /^<ap / {
                if (match($0, /prio="[0-9]+"/))
                    p = substr($0, RSTART + 6, RLENGTH - 7) + 0
                else
                    p = 0
                s = p + ($0 ~ /connauto="1"/ ? 1000 : 0)
                if (s > best) { best = s; line = $0 }
            }
            END { if (line != "") print line }'
    fi
}

build_conf() {
    L="$(pick_ap)"
    [ -n "$L" ] || { log "no usable AP in $APLIST"; return 1; }
    if [ -z "$SSID" ]; then
        SSID="$(echo "$L" | sed -n 's/.*<ssid><!\[CDATA\[\([^]]*\)\]\]><\/ssid>.*/\1/p')"
    fi
    PSK="$(echo "$L" | sed -n 's/.*<key><!\[CDATA\[\([^]]*\)\]\]><\/key>.*/\1/p')"
    [ -n "$SSID" ] || { log "could not determine SSID"; return 1; }
    [ -n "$PSK" ] || { log "no PSK for the selected AP in aplists"; return 1; }
    umask 077
    {
        echo "ctrl_interface=/var/run/wpa_supplicant"
        echo "ctrl_interface_group=0"
        echo "update_config=0"
        echo "network={"
        echo "    ssid=\"$SSID\""
        echo "    key_mgmt=WPA-PSK"
        echo "    proto=WPA RSN"
        echo "    pairwise=CCMP TKIP"
        echo "    group=TKIP CCMP"
        echo "    psk=\"$PSK\""
        echo "}"
    } > "$WPA_CONF"
    chmod 600 "$WPA_CONF"
    log "selected AP from aplists (prio=$(echo "$L" | sed -n 's/.*prio="\([0-9]*\)".*/\1/p'))"
}

log "wifi_up start"
if ! ifconfig tiwlan0 >/dev/null 2>&1; then
    log "loading wlan driver (/etc/init.d/wlan start)"
    /etc/init.d/wlan start >> "$LOG" 2>&1
    sleep 5
fi

build_conf || exit 1

t=0
while [ $t -lt 3 ]; do
    t=$((t + 1))
    if pidof wpa_supplicant >/dev/null 2>&1; then
        log "wpa_supplicant already running"
        break
    fi
    log "starting wpa_supplicant (-D tiwlan) attempt $t"
    /usr/sbin/wpa_supplicant -B -Dtiwlan -itiwlan0 -c "$WPA_CONF" >> "$LOG" 2>&1
    sleep 3
    if pidof wpa_supplicant >/dev/null 2>&1; then
        break
    fi
    sleep 3
done

sleep 5
if ! ifconfig tiwlan0 2>/dev/null | grep -q 'inet addr:'; then
    log "running DHCP"
    /sbin/udhcpc -i tiwlan0 -t 5 -T 3 -n -q >> "$LOG" 2>&1
fi
log "wifi_up done: IP=$(ifconfig tiwlan0 2>/dev/null | sed -n 's/.*inet addr:\([0-9.]*\).*/\1/p')"
exit 0
