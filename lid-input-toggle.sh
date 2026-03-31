#!/bin/bash
# Disable/enable USB input devices on lid close/open
# Uses sysfs authorized flag by USB bus path (stable across reboots)
# Skips Bluetooth (8087:0029) and Fingerprint (27c6:521d)
# Skips input suppression in docked mode (external display connected)
# → /usr/local/bin/lid-input-toggle.sh

# Accept state from argument (avoids /proc race condition)
LID_STATE="$1"
if [ -z "$LID_STATE" ]; then
    LID_STATE=$(awk '{print $2}' /proc/acpi/button/lid/LID/state)
    [ "$LID_STATE" = "closed" ] && LID_STATE="close"
fi

SKIP_IDS=("8087:0029" "27c6:521d")

is_skipped() {
    local vendor product
    vendor=$(cat "$1/idVendor" 2>/dev/null)
    product=$(cat "$1/idProduct" 2>/dev/null)
    for skip in "${SKIP_IDS[@]}"; do
        [ "$vendor:$product" = "$skip" ] && return 0
    done
    return 1
}

is_docked() {
    local count=0
    for status in /sys/class/drm/card*-*/status; do
        [ -f "$status" ] || continue
        [[ "$status" == *"-eDP-"* ]] && continue
        [ "$(cat "$status")" = "connected" ] && ((count++))
    done
    [ "$count" -gt 0 ]
}

case "$LID_STATE" in
    close|closed)
        if is_docked; then
            logger "lid-input-toggle: docked mode, skipping input suppression"
            exit 0
        fi
        for dev in /sys/bus/usb/devices/*/; do
            [ -f "$dev/idVendor" ] || continue
            is_skipped "$dev" && continue
            echo 0 > "$dev/authorized" 2>/dev/null
        done
        logger "lid-input-toggle: USB input devices deauthorized (lid closed)"
        ;;
    open)
        for dev in /sys/bus/usb/devices/*/; do
            [ -f "$dev/idVendor" ] || continue
            is_skipped "$dev" && continue
            auth=$(cat "$dev/authorized" 2>/dev/null)
            [ "$auth" = "0" ] || continue
            echo 1 > "$dev/authorized" 2>/dev/null
        done
        logger "lid-input-toggle: USB input devices reauthorized (lid opened)"
        ;;
esac
