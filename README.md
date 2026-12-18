<p align="center"><img src="Resources/icon.png" width="128" alt="Dweep app icon"></p>

<h1 align="center">Dweep</h1>

<p align="center"><b>Your MacBook notch, as an island.</b></p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-black" alt="MIT License"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-black" alt="macOS 14+">
  <img src="https://img.shields.io/badge/Swift-SwiftUI-orange" alt="Swift and SwiftUI">
</p>

<p align="center"><i>Dweep</i> (দ্বীপ) means “island” in Bangla.</p>

<p align="center"><img src="docs/home.png" alt="Dweep open over the MacBook notch, showing Now Playing, the next prayer, the next event and system rings in a Liquid Glass panel" width="820"></p>

---

Dweep turns the black notch on your MacBook into a Dynamic Island–style panel. Hover
the notch and it opens in Liquid Glass with your music, prayer times, next meeting and
system stats. Your shelf, clipboard and notes are one tab away.

It is a small native Swift and SwiftUI app: no Electron, no account and no network
calls. Everything stays on your Mac.

## Features

| | |
|---|---|
| **Music from any app** | Now Playing for Spotify, Apple Music and YouTube in Chrome, with artwork, scrubber and controls |
| **Prayer times** | Calculated on your Mac from its location (Karachi 18°/18°, Hanafi or Shafi Asr), with a heads-up 10 minutes before |
| **Up next** | Live countdown to your next calendar event |
| **System rings** | CPU, memory and battery as Apple Watch–style rings |
| **File shelf** | Drop files or screenshots on the notch and drag them out later |
| **Clipboard history** | Your last 100 copied texts, one click to copy again. Password-manager copies are skipped |
| **Quick note** | A scratchpad that saves as you type |
| **Keep awake** | One tap stops the Mac from sleeping |
| **Camera and mic alerts** | The island tells you the moment either one turns on |
| **Clean menu bar** | Hide extra menu bar icons behind the notch |
| **Liquid Glass** | Glass panel on macOS 26 and later, frosted blur on older systems, or classic black |

When something is live (music, camera, mic, keep awake), the notch grows small wings
to show it, and alerts slide out on both sides of the camera, the way the Dynamic Island
does on iPhone.

<p align="center"><img src="docs/live.png" alt="Closed notch with small wings showing artwork and a playing waveform" width="820"></p>

| Shelf | Note |
|---|---|
| <img src="docs/shelf.png" alt="Shelf tab with a drop zone for files" width="400"> | <img src="docs/note.png" alt="Quick note tab" width="400"> |

## Install

### Download

1. Download `Dweep.zip` from the [latest release](../../releases/latest) and unzip it.
2. Move **Dweep.app** to your Applications folder.
3. Dweep is not notarized yet, so macOS blocks it the first time. Run this once in Terminal:
   ```bash
   xattr -cr /Applications/Dweep.app
   ```
4. Open Dweep and hover the notch.

### Build from source

Needs macOS 14 or later and Xcode or the Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/designerfaisal3/Dweep.git
cd Dweep
./scripts/install.sh
```

This builds `Dweep.app`, copies it to `/Applications` and opens it.

To keep macOS permissions across rebuilds, sign with your own certificate:

```bash
SIGN_ID="Your Certificate Name" ./scripts/install.sh
```

## Permissions

Dweep only asks for what a feature needs.

| Permission | Used for |
|---|---|
| Location | Prayer times |
| Calendar | The “Up next” countdown |
| Automation (Spotify, Music, Chrome) | Reading and controlling what is playing |

For YouTube play and pause in Chrome, turn on **View › Developer › Allow JavaScript
from Apple Events** in Chrome. Without it Dweep still shows the video title.

## Using Dweep

- **Open:** hover the notch. Move away to close.
- **Tabs:** the icons left of the camera switch between Home, Shelf, Clipboard and Note.
- **Hide menu bar icons:** Dweep adds a small `⁄` divider to the menu bar. Hold **⌘**
  and drag the icons you want gone to the left of it, then tap the eye icon in the island.
- **Settings:** click the capsule icon in the menu bar for Liquid Glass, the Asr method,
  open at login and more.

## Project layout

```
Sources/Dweep/
  AppDelegate.swift     notch window, hover logic, menu bar
  IslandModel.swift     open, peek and live state
  Views.swift           SwiftUI island, tabs and Liquid Glass
  MusicService.swift    Now Playing and controls
  PrayerService.swift   location and prayer-time maths
  SystemMonitor.swift   CPU, memory, battery, camera, mic
  Stores.swift          clipboard, shelf, calendar, keep awake
scripts/
  build.sh              builds build/Dweep.app
  install.sh            builds, installs and opens
  package.sh            builds a release zip in dist/
```

## Contributing

Issues and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md).
Good first ideas: Bangla localisation, more prayer calculation methods, weather, timers.

## Credits

Built by **Foyzul I.**

Copyright © 2026 **[Idievo Inc.](https://idievo.com)** Released under the [MIT License](LICENSE).

Dweep is not affiliated with Apple. Dynamic Island and Liquid Glass are trademarks of Apple Inc.
