# lid-wakeup

macOS-style lid-close behavior for Linux.

## What it does

| Scenario | Input | Wake sources |
|---|---|---|
| **Lid closed** (not docked) | USB mouse/keyboard disabled | Power button only |
| **Lid closed** (docked, external monitor) | USB mouse/keyboard active | Power button only |
| **Idle sleep** (lid open) | No change | Keyboard, mouse, power button |

Replicates the three layers macOS uses for lid handling:

1. **Suspend policy** — lid close triggers S3 sleep via `systemd-logind`
2. **Input suppression** — USB HID devices are deauthorized (not powered off) when the lid closes
3. **Hybrid wake policy** — only the power button can wake the system when the lid is closed; keyboard/mouse can wake during idle sleep

## Requirements

- Linux with systemd (tested on Fedora 43, GNOME/Wayland)
- `acpid` (installed automatically by the install script)
- Root access

## Install

```bash
git clone https://github.com/qphat/lid-wakeup.git
cd lid-wakeup
sudo bash install.sh
# Reboot when prompted
```

## Uninstall

```bash
sudo bash uninstall.sh
# Reboot recommended
```

## How it works

```
┌─────────────┐     ┌──────────────────────┐     ┌─────────────────────┐
│ Lid closes   │────▶│ systemd-logind       │────▶│ System suspends     │
│ (ACPI event) │     │ HandleLidSwitch=     │     │ (S3 deep sleep)     │
│              │     │ suspend              │     │                     │
└─────────────┘     └──────────────────────┘     └──────────┬──────────┘
                                                             │
                    ┌──────────────────────┐                 │
                    │ systemd-sleep hook   │◀────────────────┘
                    │ wakeup-policy.sh     │  runs "pre" before sleep
                    │                      │
                    │ lid closed?           │
                    │  yes → strict (PWRB) │
                    │  no  → flexible (USB)│
                    └──────────────────────┘
```

### Files installed

| File | Destination | Purpose |
|---|---|---|
| `01-lid-suspend.conf` | `/etc/systemd/logind.conf.d/` | Lid suspend policy |
| `90-disable-usb-wakeup.rules` | `/etc/udev/rules.d/90-usb-power.rules` | Keep USB powered through sleep |
| `wakeup-policy.sh` | `/usr/lib/systemd/system-sleep/` | Dynamic pre/post sleep wakeup policy |
| `wakeup-policy-toggle.sh` | `/usr/local/bin/` | Toggle wakeup sources on lid events |
| `lid-input-toggle.sh` | `/usr/local/bin/` | Deauthorize/reauthorize USB HID |
| `lid-event-handler.sh` | `/etc/acpi/` | acpid event dispatcher |
| `lid-toggle-event` | `/etc/acpi/events/lid-toggle` | acpid event config |

## Customization

### Excluding devices

Edit the `SKIP_IDS` array in `lid-input-toggle.sh`, `wakeup-policy-toggle.sh`, and `wakeup-policy.sh`:

```bash
SKIP_IDS=("8087:0029" "27c6:521d")  # Bluetooth, Fingerprint
```

Find your device IDs with:
```bash
for d in /sys/bus/usb/devices/*/; do
  [ -f "$d/idVendor" ] && echo "$(basename $d): $(cat $d/idVendor):$(cat $d/idProduct) $(cat $d/product 2>/dev/null)"
done
```

### Lid switch path

The lid switch path varies by machine. Find yours with:
```bash
find /proc/acpi/button/lid -name state
```

Scripts use the wildcard `/proc/acpi/button/lid/*/state` to handle both automatically.

### ACPI wakeup sources

Check your wakeup sources with `cat /proc/acpi/wakeup` and adjust the `set_acpi_wakeup` calls in the wakeup scripts to match your hardware.

## Verify

```bash
# Check wakeup sources (only PWRB enabled after lid close)
cat /proc/acpi/wakeup

# Check USB wakeup state
for d in /sys/bus/usb/devices/*/; do
  [ -f "$d/product" ] && echo "$(cat $d/product): wakeup=$(cat $d/power/wakeup 2>/dev/null)"
done

# Watch live logs
journalctl -f | grep -E "wakeup-policy|lid-input-toggle"
```

## License

MIT
