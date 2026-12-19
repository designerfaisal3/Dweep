<p align="center"><img src="Resources/icon.png" width="128" alt="Dweep app icon"></p>

<h1 align="center">Dweep</h1>

<p align="center"><b>A free, open-source Dynamic Island for your MacBook notch.</b></p>

<p align="center">
  <a href="https://github.com/designerfaisal3/Dweep/releases/latest"><img src="https://img.shields.io/github/v/release/designerfaisal3/Dweep?color=black&label=release" alt="Latest release"></a>
  <a href="https://github.com/designerfaisal3/Dweep/actions/workflows/build.yml"><img src="https://github.com/designerfaisal3/Dweep/actions/workflows/build.yml/badge.svg" alt="Build status"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-black" alt="MIT License"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-black" alt="macOS 14 or later">
  <img src="https://img.shields.io/badge/Apple%20silicon-native-black" alt="Native on Apple silicon">
</p>

<p align="center"><img src="docs/home.png" alt="Dweep open over the MacBook notch, showing a YouTube video with its thumbnail, the next prayer, the next event and system rings in a Liquid Glass panel" width="820"><br>
<sub>Thumbnail: <a href="https://peach.blender.org/">Big Buck Bunny</a> © Blender Foundation, <a href="https://creativecommons.org/licenses/by/3.0/">CC BY 3.0</a></sub></p>

Dweep is a native macOS app that turns the notch on your MacBook into an interactive
panel, like the Dynamic Island on iPhone. Hover over the notch and it opens in Liquid
Glass with your music, prayer times, next meeting and system stats. A file shelf,
clipboard history and a quick note are one tab away.

It is written in Swift and SwiftUI, with no Electron, no account and no analytics.

*Dweep* (দ্বীপ) means “island” in Bangla.

## Features

| | |
|---|---|
| **Now Playing** | Spotify, Apple Music and YouTube in Google Chrome, with artwork (the video thumbnail for YouTube), progress and play, pause and skip |
| **Prayer times** | Calculated on your Mac from its location (Karachi 18°/18°, Hanafi or Shafi Asr), with an alert 10 minutes before each prayer |
| **Up next** | A live countdown to your next calendar event in the coming 24 hours |
| **System rings** | CPU, memory and battery as Apple Watch–style rings, with low-battery and charger alerts |
| **File shelf** | Drop files or screenshots on the notch and drag them out later |
| **Clipboard history** | Your last 100 copied texts, one click to copy again. Copies that password managers mark as concealed are skipped |
| **Quick note** | A scratchpad that saves as you type |
| **Keep awake** | One tap stops your Mac's display from sleeping |
| **Camera and microphone alerts** | The island tells you when the camera or the default microphone turns on |
| **Clean menu bar** | Hide menu bar icons you don't need behind the notch |
| **Liquid Glass** | Glass panel on macOS 26 or later, frosted blur on earlier versions, or classic black |

When something is live (music, camera, microphone or keep awake), the notch grows small
wings to show it. Short alerts slide out on both sides of the camera.

<p align="center"><img src="docs/live.png" alt="Closed notch with small wings showing artwork and a playing waveform" width="820"></p>

| Shelf | Note |
|---|---|
| <img src="docs/shelf.png" alt="Shelf tab with a drop zone for files" width="400"> | <img src="docs/note.png" alt="Quick note tab" width="400"> |

## Requirements

- macOS 14 Sonoma or later
- A Mac with Apple silicon. Dweep is designed for MacBooks with a notch; on other Macs it
  shows a small island at the top centre of the screen.

## Install

### Download

1. Download `Dweep.zip` from the [latest release](https://github.com/designerfaisal3/Dweep/releases/latest) and unzip it.
2. Move **Dweep.app** to your Applications folder.
3. Dweep is not notarized by Apple yet, so macOS blocks it the first time you open it.
   Run this once in Terminal:
   ```bash
   xattr -cr /Applications/Dweep.app
   ```
4. Open Dweep and hover over the notch.

### Build from source

You need Xcode or the Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/designerfaisal3/Dweep.git
cd Dweep
./scripts/install.sh
```

This builds `Dweep.app`, copies it to `/Applications` and opens it.

macOS links permissions to the app's code signature, and the default build uses an
ad-hoc signature, so macOS asks for permissions again after each rebuild. To keep them,
sign with your own certificate:

```bash
SIGN_ID="Your Certificate Name" ./scripts/install.sh
```

## Permissions and privacy

Dweep asks only for what a feature needs.

| Permission | Used for |
|---|---|
| Location | Prayer times |
| Calendars | The “Up next” countdown |
| Automation (Spotify, Music, Google Chrome) | Reading and controlling what is playing |

Your notes, clipboard history, shelf and settings are stored only on your Mac. Dweep has
no account, no analytics and no server of its own. It makes only two kinds of network
request:

- the standard macOS lookup that turns your location into a city name for the prayer card
- while a YouTube video is playing in Chrome, a download of that video's thumbnail from
  YouTube's image server (`i.ytimg.com`), shown as the artwork

To play and pause YouTube from the notch, turn on **View › Developer › Allow JavaScript
from Apple Events** in Chrome. Without it, Dweep still shows the video title.

## Using Dweep

- **Open:** hover over the notch. Move the pointer away to close it.
- **Tabs:** the icons to the left of the camera switch between Home, Shelf, Clipboard and Note.
- **Hide menu bar icons:** Dweep adds a small `⁄` divider to the menu bar. Hold **⌘** and
  drag the icons you want to hide to the left of the divider, then click the menu bar
  button to the right of the camera in the island.
- **Settings:** click the capsule icon in the menu bar for Liquid Glass, the Asr method,
  open at login and clearing clipboard history.

## Project structure

```
Sources/Dweep/
  AppDelegate.swift     notch window, hover detection, menu bar
  IslandModel.swift     open, peek and live states
  Views.swift           SwiftUI island, tabs and Liquid Glass
  MusicService.swift    Now Playing and media controls
  PrayerService.swift   location and prayer-time calculation
  SystemMonitor.swift   CPU, memory, battery, camera and microphone
  Stores.swift          clipboard, shelf, calendar and keep awake
scripts/
  build.sh              builds build/Dweep.app
  install.sh            builds, installs and opens Dweep
  package.sh            builds a release zip in dist/
```

## Contributing

Issues and pull requests are welcome. Please read [CONTRIBUTING.md](CONTRIBUTING.md) first.
Ideas to start with: Bangla localisation, more prayer calculation methods, weather and timers.

## Credits

Built by **Foyzul I.**

Copyright © 2026 **[Idievo Inc.](https://idievo.com)** Released under the [MIT License](LICENSE).

Dweep is not affiliated with Apple Inc. Dynamic Island, Liquid Glass, Apple Music, Apple
Watch and macOS are trademarks of Apple Inc.
