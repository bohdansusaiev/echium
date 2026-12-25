<div align="center">

<img src="docs/images/icon.png" width="128" alt="Fonola's icon: a white glass note over violet hills">

# Fonola

**Experience YouTube Music on the Mac as it should be.**

An extremely fast and reliable player for the Mac, built only with Apple's own tools. No browser tab needed.

![macOS 15 or later](https://img.shields.io/badge/macOS-15%20or%20later-6246d9) ![Swift 6](https://img.shields.io/badge/Swift-6-f58a22) [![MIT License](https://img.shields.io/badge/license-MIT-6246d9)](LICENSE)

[Get Fonola](#get-fonola) · [First steps](#first-steps) · [Features](#features) · [Compare](#how-it-compares) · [Privacy](#privacy) · [Report a bug](https://github.com/bohdansusaiev/fonola/issues)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/dark-album.png">
  <img src="docs/images/light-album.png" width="900" alt="Fonola's window: the sidebar, an album, and Up Next on the right">
</picture>

</div>

## Why Fonola

YouTube Music has no native Mac app, so you have to open a browser every time you want to listen. Fonola gives you a
native experience: a window that looks, feels and behaves like the rest of your Mac, and sometimes even better than
Apple Music.

- **It feels instant.** Go Back and you're exactly where you left off, with nothing to reload.
- **It stays out of the way.** A hidden window does no work, so your battery goes to the music.
- **It belongs on macOS.** The play keys, Control Center, AirPlay and widgets work the way you expect.

## Get Fonola

You need a Mac with **macOS 15 or later**. The glass look needs macOS 26.

**With [Homebrew](https://brew.sh)**, in Terminal:

```sh
brew install --cask bohdansusaiev/tap/echium
```

Fonola was called Echium until now, so version 0.2.0, the newest download, still has the old name. The next version
is Fonola, and your sign-in, settings and downloads stay.

**Or download it** from the [latest release](https://github.com/bohdansusaiev/fonola/releases/latest): `apple-silicon`
for a Mac with an M chip, `intel` for an older one. Open the file and drag the app to Applications.

Apple hasn't checked Fonola, because that takes a paid developer account. So the first time you open the downloaded
app, macOS stops it. Open **System Settings › Privacy & Security**, scroll down and click **Open Anyway**. You do this
once. The Homebrew version skips this step by removing macOS's download mark from Fonola.

<details>
<summary><b>Build it yourself</b></summary>

You need [Xcode](https://apps.apple.com/app/xcode/id497799835) 26 or later.

```sh
git clone https://github.com/bohdansusaiev/fonola.git
cd fonola
./scripts/package.sh --open
```

The finished app is in the `dist` folder.
</details>

## First steps

1. Click **Sign In** and use your Google account, on Google's own page. Your playlists and likes appear in the sidebar.
   You can also skip this and just search.
2. Press <kbd>⌘</kbd> <kbd>F</kbd>, type a song or an artist, and click a song to play it.
3. Close the window whenever you like. The music goes on, and a click on Fonola in the Dock brings it back.
   For controls in the menu bar, turn on **Show Fonola in the menu bar** in Settings.
4. Press <kbd>⌘</kbd> <kbd>,</kbd> for Settings: light or dark, where the player sits, lyrics and downloads.

## Features

| Listen | Browse | On your Mac |
| --- | --- | --- |
| Your playlists, likes, albums and artists | Home, Explore and search as you type | A floating mini player, and a menu bar player if you want one |
| Synced lyrics | Back and Forward with a two-finger swipe | Media keys, Control Center and AirPlay |
| Up Next, Autoplay and radio | Make and edit playlists | Desktop widgets |
| Podcasts that go on where you stopped, at their own speed | Follow podcasts and see new episodes | 15 seconds back and 30 on, in every player |
| Downloads for offline listening | Comments and related songs | A Dock icon that can move with the music |
| A sleep timer | Light and dark, with the player at the bottom, top or side | Kept in macOS's sandbox: it can only reach what it needs |

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/dark-artist.png">
  <img src="docs/images/light-artist.png" width="49%" alt="An artist's page, with top songs and videos">
</picture>
<img src="docs/images/dark-now.png" width="49%" alt="Now Playing, with the cover's colours filling the window">

<sub>Screenshots of the app, signed out. Music by Scott Buckley, Broke For Free and Kai Engel.</sub>

## How it compares

| | Fonola | [ytms](https://github.com/kasvith/ytms) | [Kaset](https://github.com/sozercan/kaset) | [YouTube Music web app](https://music.youtube.com) |
| --- | --- | --- | --- | --- |
| What it is | Mac app | Mac app | Mac app | Browser tab |
| What plays the music | macOS | macOS | [macOS, or a hidden web page](https://github.com/sozercan/kaset/blob/main/docs/playback.md) when a song can't | The browser |
| Offline downloads | ✅ | ✅ | – | ✅ with Premium |
| Floating mini player | ✅ | ✅ | ✅ | – |
| Menu bar player | ✅ | ✅ | – | – |
| Desktop widgets | ✅ | ✅ | – | – |
| Lyrics | Synced | Synced | Synced | Plain |
| Crossfade | ✅ | ✅ | ✅ | – |
| Equaliser | Not yet | – | ✅ | – |
| Podcast library | ✅ | – | ✅ | ✅ |
| Siri and Shortcuts | Not yet | – | ✅ | – |
| Languages | English | English | 18 | Many |
| To get it | Download or Homebrew | Download | Download or Homebrew | Nothing to install |

<sub>A dash means we found no mention of it. Checked in December 2026 against each project's README and release notes
(Kaset 0.16.1) and, for the web app, press reports. Something wrong? Tell us in
[Issues](https://github.com/bohdansusaiev/fonola/issues).</sub>

**Pick Fonola** for speed, offline music and controls all over your Mac. **Pick Kaset** if you need an equaliser,
Siri or another language today. **Stay with the web app** if you want YouTube's newest features first.

### Speed

Fonola grew out of ytms, so the two were timed side by side on one Mac:

| | ytms 0.0.26 | Fonola |
| --- | --- | --- |
| Click to sound | 736 ms | **489 ms** |
| Playlists in the sidebar after opening | 1.05 s | **0.48 s** |
| Memory after visiting 12 pages | 243 MB | **144 MB** |

<sub>December 2026, before the first release. Click to sound was timed against a simulated YouTube, so your network adds
to both. Memory is from a small test library: a big one takes more. Kaset and the web app
haven't been timed.</sub>

## Privacy

- Your Google session is kept in the macOS Keychain and sent only to Google and YouTube.
- There are no analytics, and Fonola has no server of its own.
- To find lyrics, Fonola sends the song's title, artist, album and length to [LRCLIB](https://lrclib.net), and nothing about you.
- Fonola runs in macOS's sandbox. It can use the internet and your Music folder, not your other files.
- Signing out deletes the session from your Mac.

## Keyboard shortcuts

| Shortcut | What it does |
| --- | --- |
| <kbd>Space</kbd> | Play or pause |
| <kbd>⌘</kbd> <kbd>→</kbd> / <kbd>⌘</kbd> <kbd>←</kbd> | Next / previous song |
| <kbd>⌘</kbd> <kbd>F</kbd> | Search |
| <kbd>⌘</kbd> <kbd>[</kbd> / <kbd>⌘</kbd> <kbd>]</kbd> | Back / forward |
| <kbd>⇧</kbd> <kbd>⌘</kbd> <kbd>N</kbd> | Now Playing |
| <kbd>⌥</kbd> <kbd>⌘</kbd> <kbd>M</kbd> | Mini player |

## Questions

<details>
<summary><b>Do I need YouTube Premium?</b></summary>

No. Sign in to see your library and history. Songs that only Premium members can play still need Premium.
</details>

<details>
<summary><b>Is this an official app?</b></summary>

No. Fonola is an independent project. It isn't made, endorsed or supported by YouTube or Google.
</details>

## Credits

Fonola is based on [ytms](https://github.com/kasvith/ytms) by Kasun Vithanage, and began as a fork of it. Thanks!

Released under the [MIT License](LICENSE). YouTube Music is a trademark of Google LLC.
