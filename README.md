<p align="center"><img src="Resources/icon-1024.png" width="160" alt="Graphire Tablet icon"></p>

# Graphire Tablet

A small native **Apple Silicon** driver and menu-bar settings app for the **Wacom Graphire** family of USB tablets: Graphire, Graphire2, Graphire3, Graphire4, and the Volito, PenPartner2 and early Bamboo models that use the same protocol.

Wacom's last drivers for these tablets are Intel-only. On Apple Silicon Macs they run only through Rosetta 2, which Apple is phasing out after macOS 27, and their settings panel no longer appears in System Settings. This app replaces the whole driver with about 1,000 lines of Swift. It runs natively and has no kernel extension.

## Features

- **Pen mode (absolute):** map the tablet to the built-in display, any external display, or all displays. Optional *force proportions*.
- **Mouse mode (relative):** with adjustable speed.
- **Pressure** goes to drawing apps as native macOS tablet events. **Eraser** is recognised.
- **Tip feel:** set how hard you press before a click, with a live pressure meter.
- **Pressure curve:** soft, linear or firm.
- **Side switch:** assign the upper and lower halves to right click, double click, middle click, left click, or disabled.
- **Left-handed mode** (tablet rotated 180°) and **jitter smoothing**.
- **Graphire mouse (puck)** supports adjustable pointer speed from 0.25× to 12×, jitter reduction and a configurable scroll wheel and wheel click. You can leave the puck on the tablet while using another mouse or trackpad. The original ET-0405-U also supports an optional lift-off height for repositioning the mouse.
- **Graphire4 tablet buttons and wheel:** assign each button to back, forward, undo, redo or a click; the wheel scrolls or zooms.
- Menu-bar icon, **open at login**, and recovers after sleep and when the tablet is unplugged and plugged back in.

<p align="center">
  <img src="screenshots/general.png" width="320" alt="General settings with an illustration of the connected Wacom Graphire">
  <img src="screenshots/settings.png" width="320" alt="Mouse settings for the cordless Graphire mouse">
</p>

## Requirements

- Apple Silicon Mac, macOS 13 or later (developed on macOS 27).
- A supported tablet, connected by USB (see below).
- **The Wacom driver must not be running**, because only one program can control the tablet at a time. See [Disabling the Wacom driver](#disabling-the-wacom-driver).

## Supported tablets

| Model | USB ID | Status |
|---|---|---|
| Graphire (ET-0405-U) | `056A:0010` | ✅ tested |
| Graphire2 4x5 / 5x7 | `0011` / `0012` | untested |
| Graphire3 4x5 / 6x8 | `0013` / `0014` | untested |
| Graphire4 4x5 / 6x8 (with tablet buttons and wheel) | `0015` / `0016` | untested |
| Bamboo1, Bamboo1 4x6 / 5x8 / Medium | `0069` / `006A` / `006B` / `0019` | untested |
| Volito, Volito2 4x5 / 2x3, PenStation2, PenPartner2 | `0060`–`0064` | untested |

All of these use the same data format (taken from the Linux kernel driver); only tablet size, pressure range and resolution differ. Untested models should work, but if you have one, please [open an issue](../../issues) to say whether it does. The Graphire Bluetooth model, BambooFun, later Bamboos and Intuos tablets use other protocols and are **not** supported.

To see your tablet's USB ID: **Apple menu → About This Mac → More Info → System Report → USB**, look for *Product ID*.

## Install

### From a release

1. Download `Graphire-Tablet.zip` from [Releases](../../releases), unzip it, and move **Graphire Tablet.app** to `/Applications`.
2. The app is signed but **not notarized**, so macOS will block it on first launch. Remove the quarantine flag:
   ```bash
   xattr -dr com.apple.quarantine "/Applications/Graphire Tablet.app"
   ```
3. Open the app. When asked, allow it in **System Settings → Privacy & Security → Accessibility**. It needs this to move the pointer.

### From source

Requires Xcode or the Command Line Tools.

```bash
git clone https://github.com/portwally/graphire-tablet.git
cd graphire-tablet
./build.sh install     # builds, copies to /Applications and launches
```

`./build.sh` alone only builds into `build/`. The script signs with your first *Apple Development* identity if you have one, otherwise ad-hoc. With a stable identity, the Accessibility permission survives rebuilds.

## Usage

Click the **pencil icon** in the menu bar:

- **Settings…** has three tabs. **General** shows an illustration of the connected tablet, its active tool and tablet-wide settings. An unplugged USB cable appears when no tablet is connected. **Pen** controls screen mapping, pressure and side switches. **Mouse** controls pointer speed, jitter reduction, the cordless mouse wheel and lift-off height. Mouse speed also applies when the pen uses relative mode.
- Hover over an ⓘ beside a setting for a quick explanation, or click it to keep the tip open while you read.
- **Open at Login:** on by default after first launch.
- The menu warns you if the Wacom driver is still running.
- Opening the app again (Finder, Spotlight or Launchpad) also opens Settings.

Hover the pen to move the pointer, and touch the tablet to click. Pressure is sent only while the tip is down.

In **Mouse → Scroll wheel**, choose **1–10 lines per notch** and optionally reverse the direction. The default is one line per notch. The app you scroll determines the size of a line. **Wheel click** defaults to Middle Click. You can also choose Left Click, Right Click, Double Click or Disabled. The wheel still scrolls with its click disabled.

In **Mouse → Tracking**, lower **Jitter reduction** if fine movements feel sluggish. Raise it if the pointer drifts while the puck is still. The scale runs from Off to 8 and defaults to 3. To measure your puck, choose **Calibrate… → Start**, then let go of it. After two seconds, the driver samples four seconds of resting movement and sets the lowest level that covers the measured jitter. You can adjust the level afterward.

### Adjust mouse lift-off on the ET-0405-U

1. In **Settings → Mouse**, enable **Stop tracking when lifted** and rest the cordless mouse flat on the tablet.
2. Select **Calibrate**. Keep the mouse flat and sweep the whole tablet during the 10-second countdown, including the edges and corners. You can cancel and start again.
3. Calibration sets **Lift-off height** one step above the highest relative reading from the sweep. Try lifting the mouse, moving it sideways and setting it down. Lower the slider to stop tracking sooner, or raise it if normal movement stops tracking.

**Height above tablet** shows the current reading on the same relative scale, with zero at the calibrated resting position. Select **Recalibrate** to repeat the sweep. Lift-off is disabled by default.

## Disabling the Wacom driver

If you installed Wacom's driver (or the patched one from [wacom-driver-fix](https://github.com/thenickdude/wacom-driver-fix)), stop it without deleting anything:

```bash
launchctl bootout gui/$(id -u)/com.wacom.wacomtablet
launchctl disable gui/$(id -u)/com.wacom.wacomtablet
```

To go back to the Wacom driver, quit Graphire Tablet, turn off *Open at Login*, then:

```bash
launchctl enable gui/$(id -u)/com.wacom.wacomtablet
launchctl bootstrap gui/$(id -u) /Library/LaunchAgents/com.wacom.wacomtablet.plist
```

## How it works

- **IOKit HID:** the app opens the tablet exclusively, so macOS's generic mouse driver doesn't also move the pointer. It then sends feature report `2 = [0x02, 0x02]`, which switches the tablet from its power-on mouse mode to full tablet mode.
- **Input report 2** (8 bytes) carries proximity, the tool type (pen, eraser or mouse), X (0–10206), Y (0–7422), pressure (0–511) and buttons. The layout comes from the Linux kernel's `wacom_graphire_irq` and was checked on real hardware. See the comment at the top of [`Sources/TabletDriver.swift`](Sources/TabletDriver.swift).
- **Core Graphics events:** the app posts mouse events with the tablet-point subtype and pressure, plus tablet-proximity events, so drawing apps see a real pen.

| File | Purpose |
|---|---|
| `Sources/TabletDriver.swift` | USB HID access, report parsing, event posting |
| `Sources/Models.swift` | Supported tablets: USB IDs, size, pressure, resolution |
| `Sources/Settings.swift` | Settings saved in UserDefaults |
| `Sources/SettingsView.swift` | SwiftUI settings window, login item |
| `Sources/Displays.swift` | Display lookup and screen rectangles |
| `Sources/App.swift` | Menu-bar app, permissions |
| `build.sh` | Build, sign, install |

The log is at `~/Library/Logs/GraphireTablet.log`.

## Status

Tested on a Graphire (ET-0405-U): pen tracking, tip click, side switch, screen mapping (built-in and external display).
Not yet tested: pressure in specific drawing apps, the eraser, the Graphire mouse, and all other models. Issues and pull requests are welcome.

## Credits

- Report format and mode switch: the Linux kernel `hid-wacom` driver.
- [wacom-driver-fix](https://github.com/thenickdude/wacom-driver-fix), which kept the old Wacom drivers alive on modern macOS.

Wacom and Graphire are trademarks of Wacom Co., Ltd. This project is not affiliated with Wacom.

## License

[MIT](LICENSE)
