#!/bin/bash
set -euo pipefail

if [ "$EUID" -ne 0 ]; then
    echo "Run with sudo: sudo bash $0"
    exit 1
fi

echo "=== Removing macOS-style lid behavior ==="

systemctl disable --now disable-wakeup-sources.service 2>/dev/null || true
systemctl disable --now acpid 2>/dev/null || true

rm -f /etc/systemd/logind.conf.d/01-lid-suspend.conf
rm -f /etc/udev/rules.d/90-disable-usb-wakeup.rules
rm -f /etc/udev/rules.d/90-usb-power.rules
rm -f /etc/systemd/system/disable-wakeup-sources.service
rm -f /usr/local/bin/disable-wakeup-sources.sh
rm -f /usr/local/bin/lid-input-toggle.sh
rm -f /usr/local/bin/wakeup-policy-toggle.sh
rm -f /etc/acpi/lid-event-handler.sh
rm -f /etc/acpi/events/lid-toggle
rm -f /usr/lib/systemd/system-sleep/wakeup-policy.sh

systemctl daemon-reload
udevadm control --reload-rules
udevadm trigger

echo "Done. Reboot recommended."
