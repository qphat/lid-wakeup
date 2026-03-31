#!/bin/bash
set -euo pipefail

SRCDIR="$(cd "$(dirname "$0")" && pwd)"

echo "=== macOS-style lid behavior installer (hybrid wake) ==="
echo ""

if [ "$EUID" -ne 0 ]; then
    echo "Run with sudo: sudo bash $0"
    exit 1
fi

# ─── Remove old static wakeup service if present ───
if systemctl is-enabled disable-wakeup-sources.service &>/dev/null; then
    echo "[0/6] Removing old static wakeup service..."
    systemctl disable --now disable-wakeup-sources.service 2>/dev/null || true
    rm -f /etc/systemd/system/disable-wakeup-sources.service
    rm -f /usr/local/bin/disable-wakeup-sources.sh
fi

# ─── Layer 1: logind lid-close suspend + clamshell ───
echo "[1/6] Configuring systemd-logind..."
mkdir -p /etc/systemd/logind.conf.d
cp "$SRCDIR/01-lid-suspend.conf" /etc/systemd/logind.conf.d/

# ─── Layer 2: udev rules for USB power management ───
echo "[2/6] Installing udev rules (USB power)..."
rm -f /etc/udev/rules.d/90-disable-usb-wakeup.rules
cp "$SRCDIR/90-disable-usb-wakeup.rules" /etc/udev/rules.d/90-usb-power.rules

# ─── Layer 3: Install acpid ───
echo "[3/6] Installing acpid..."
if ! rpm -q acpid &>/dev/null; then
    dnf install -y acpid
fi

# ─── Layer 4: Input toggle + wakeup policy scripts ───
echo "[4/6] Installing lid scripts..."
install -m 755 "$SRCDIR/lid-input-toggle.sh" /usr/local/bin/
install -m 755 "$SRCDIR/wakeup-policy-toggle.sh" /usr/local/bin/
install -m 755 "$SRCDIR/lid-event-handler.sh" /etc/acpi/

# ─── Layer 5: acpid event hook ───
echo "[5/6] Configuring acpid lid event..."
mkdir -p /etc/acpi/events
cp "$SRCDIR/lid-toggle-event" /etc/acpi/events/lid-toggle

# ─── Layer 6: Dynamic wakeup policy (systemd-sleep hook) ───
echo "[6/6] Installing systemd-sleep wakeup policy..."
install -m 755 "$SRCDIR/wakeup-policy.sh" /usr/lib/systemd/system-sleep/

# ─── Activate ───
echo ""
echo "Activating services..."
systemctl daemon-reload
systemctl enable --now acpid
systemctl restart acpid
udevadm control --reload-rules
udevadm trigger

echo ""
echo "=== Done ==="
echo ""
echo "Behavior:"
echo "  Lid closed → sleep → only power button wakes"
echo "  Idle sleep (lid open) → keyboard/mouse can wake"
echo "  Docked + lid closed → input stays active, strict wake policy"
echo ""
echo "Verify after reboot:"
echo "  cat /proc/acpi/wakeup                       # XHC0/XHC1 enabled (flexible)"
echo "  systemctl status acpid                       # active"
echo "  journalctl -t wakeup-policy -t lid-input-toggle  # event logs"
echo ""
echo "⚠  Reboot required for logind changes to take effect."
read -p "Reboot now? [y/N] " -n 1 -r
echo
[[ $REPLY =~ ^[Yy]$ ]] && reboot
