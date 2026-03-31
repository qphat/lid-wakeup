#!/bin/bash
# Toggle wakeup policy based on lid state
# Called by acpid lid-event-handler.sh with "close" or "open" as $1
# → /usr/local/bin/wakeup-policy-toggle.sh

# Accept state from argument (avoids /proc race condition)
LID_STATE="$1"
if [ -z "$LID_STATE" ]; then
    LID_STATE=$(awk '{print $2}' /proc/acpi/button/lid/LID/state)
    [ "$LID_STATE" = "closed" ] && LID_STATE="close"
fi

SKIP_IDS=("8087:0029" "27c6:521d")

set_acpi_wakeup() {
    local target="$1" desired="$2"
    local current
    current=$(awk -v dev="$target" '$1 == dev {print $3}' /proc/acpi/wakeup)
    if [ "$desired" = "enable" ] && [ "$current" = "*disabled" ]; then
        echo "$target" > /proc/acpi/wakeup
    elif [ "$desired" = "disable" ] && [ "$current" = "*enabled" ]; then
        echo "$target" > /proc/acpi/wakeup
    fi
}

is_skipped() {
    local dev="$1" vendor product
    vendor=$(cat "$dev/idVendor" 2>/dev/null)
    product=$(cat "$dev/idProduct" 2>/dev/null)
    for skip in "${SKIP_IDS[@]}"; do
        [ "$vendor:$product" = "$skip" ] && return 0
    done
    return 1
}

set_usb_wakeup() {
    local state="$1"
    for dev in /sys/bus/usb/devices/*/; do
        [ -f "$dev/idVendor" ] || continue
        is_skipped "$dev" && continue
        [ -f "$dev/power/wakeup" ] && echo "$state" > "$dev/power/wakeup" 2>/dev/null
    done
}

case "$LID_STATE" in
    close|closed)
        set_acpi_wakeup XHC0 disable
        set_acpi_wakeup XHC1 disable
        set_acpi_wakeup GPP0 disable
        set_acpi_wakeup GP17 disable
        set_acpi_wakeup GP18 disable
        set_usb_wakeup "disabled"
        logger "wakeup-policy-toggle: strict (lid closed)"
        ;;
    open)
        set_acpi_wakeup XHC0 enable
        set_acpi_wakeup XHC1 enable
        set_usb_wakeup "enabled"
        logger "wakeup-policy-toggle: flexible (lid opened)"
        ;;
esac
