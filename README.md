# LinuxCast

View and control the Linux desktop running on an Android phone from a Mac, over a USB cable.

## Installation
Requires macOS 13 or later and `adb` (`brew install --cask android-platform-tools`). The phone needs its own
`linux-cast` server, which is not part of this repository.

1. Download the DMG from [Releases](https://github.com/quanghuuxx/linux-cast-macos/releases), open it and drag
   LinuxCast to Applications.
2. The app is not notarized by Apple, so macOS blocks the first launch. Try to open it once, then go to
   System Settings → Privacy & Security and click Open Anyway.

To build it yourself, with Xcode Command Line Tools:

```sh
scripts/make-app.sh    # creates dist/LinuxCast.app for Apple Silicon and Intel
scripts/make-dmg.sh    # creates the DMG as well
```

## Usage
1. Turn on USB debugging on the phone, connect the cable and start the `linux-cast` server on the phone.
2. Open `LinuxCast.app`. It finds the phone by itself and reconnects when the link drops.

| Shortcut | Action |
|---|---|
| Cmd | Acts as Ctrl; choose Send Cmd as Super in the LinuxCast menu to change it |
| Cmd+Ctrl+F or 🌐F | Full screen |
| Cmd+Shift+I | Statistics |
| Cmd+Q | Quit |

All other keys go to Linux, except shortcuts macOS takes first, such as Cmd+Tab. Actual Size (1:1) is in the View menu
and Scroll Speed is in the LinuxCast menu.

View > Resolution sets the size of the Linux desktop. 1920 × 1080 (the default) suits a Full HD monitor; 2304 × 1440 is
sharper on a Retina display. Changing it reconnects to the phone.

Copied text is shared both ways if the phone server supports it. The Mac clipboard is sent only when you switch to the
LinuxCast window, and never when a password manager marks it as private.

## Development
```sh
swift build
swift test             # requires full Xcode
```

To try the app without a phone, create `sample.h265` with the ffmpeg command in section 9 of `docs/PLAN.md`, then run
these in two Terminal windows:

```sh
python3 tools/mock_server.py sample.h265
swift run -c release LinuxCast --connect 127.0.0.1:9999
```

More documentation, in Vietnamese: `docs/PLAN.md` (requirements and protocol), `docs/REVIEW.md` (corrections to the
plan) and `PROTOCOL-NOTES.md` (protocol proposals).

## License
Copyright (C) 2026 quanghuuxx

Released under the [GNU GPL version 3](LICENSE) or later. You may use, modify and share it, but if you distribute this
app or anything based on its source code, you must provide the source under the same license. There is no warranty.
