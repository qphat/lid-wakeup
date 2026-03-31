# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What This Is

macOS-style lid-close behavior for Linux (Fedora/GNOME/Wayland). Replicates three layers:
1. Lid close → suspend (systemd-logind)
2. Input suppression — USB HID deauthorized when lid closes (sysfs)
3. Hybrid wake policy — strict (PWRB only) when lid closed, flexible (USB HID allowed) when idle sleep

## Architecture

```
Lid close → systemd-logind suspends
         → systemd-sleep hook (wakeup-policy.sh) checks lid state:
             closed → disable XHC0/XHC1/GPP0/GP17/GP18 + USB wakeup (strict)
             open   → enable XHC0/XHC1 + USB wakeup (flexible)
         → acpid lid-event-handler.sh dispatches:
             lid-input-toggle.sh  — deauthorize/reauthorize USB devices
             wakeup-policy-toggle.sh — toggle ACPI wakeup sources
```

Note: acpid may not see lid events on systems where logind grabs them first. The systemd-sleep hook is the primary enforcement point.

## Key Gotchas

- Lid switch path varies by machine (`LID`, `LID0`, etc.) — scripts use wildcard `/proc/acpi/button/lid/*/state`
- `/proc/acpi/button/lid/*/state` may be empty during systemd-sleep hook execution on some systems
- Bluetooth (8087:0029) and Fingerprint (27c6:521d) are excluded from all rules
- USB controllers: XHC0 (pci:0000:04:00.3), XHC1 (pci:0000:04:00.4) — AMD Renoir

## Install / Uninstall

```bash
sudo bash install.sh
sudo bash uninstall.sh
```

## File → Destination Map

| File | Installs to |
|---|---|
| `01-lid-suspend.conf` | `/etc/systemd/logind.conf.d/` |
| `90-disable-usb-wakeup.rules` | `/etc/udev/rules.d/90-usb-power.rules` |
| `wakeup-policy.sh` | `/usr/lib/systemd/system-sleep/` |
| `wakeup-policy-toggle.sh` | `/usr/local/bin/` |
| `lid-input-toggle.sh` | `/usr/local/bin/` |
| `lid-event-handler.sh` | `/etc/acpi/` |
| `lid-toggle-event` | `/etc/acpi/events/lid-toggle` |
