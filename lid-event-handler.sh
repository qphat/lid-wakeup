#!/bin/bash
# acpid handler for lid events
# → /etc/acpi/lid-event-handler.sh
#
# acpid passes: %e = event, %s = slot, %b = state (close/open)
# We pass the state to scripts instead of reading /proc (race condition)

STATE="$3"

# Fallback: if acpid doesn't pass state, wait briefly then read /proc
if [ -z "$STATE" ]; then
    sleep 0.5
    STATE=$(awk '{print $2}' /proc/acpi/button/lid/LID/state)
    [ "$STATE" = "closed" ] && STATE="close"
fi

# Write state file for systemd-sleep hook (avoids race there too)
case "$STATE" in
    close) echo "closed" > /run/lid-wakeup-policy ;;
    open)  rm -f /run/lid-wakeup-policy ;;
esac

/usr/local/bin/lid-input-toggle.sh "$STATE"
/usr/local/bin/wakeup-policy-toggle.sh "$STATE"
