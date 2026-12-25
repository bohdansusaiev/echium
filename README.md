<div align="center">

<img src="docs/images/icon.png" width="128" alt="Fonola's icon: a white glass note over violet hills">

# Fonola

**Experience YouTube Music on the Mac as it should be.**

A fast, reliable player written in Swift. You can close that browser tab now.

![macOS 15 or later](https://img.shields.io/badge/macOS-15%20or%20later-6246d9) ![Swift 6](https://img.shields.io/badge/Swift-6-f58a22) [![MIT License](https://img.shields.io/badge/license-MIT-6246d9)](LICENSE)

[Get Fonola](#get-fonola) · [First steps](#first-steps) · [Features](#features) · [Compare](#how-it-compares) · [Privacy](#privacy) · [Report a bug](https://github.com/bohdansusaiev/fonola/issues)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/dark-album.png">
  <img src="docs/images/light-album.png" width="900" alt="Fonola's window: the sidebar, an album with the playing song in violet, and Up Next on the right">
</picture>

</div>

## Why Fonola

YouTube Music doesn't have a Mac app, so listening means keeping a browser tab open somewhere. Fonola is a normal Mac
window instead, and in places we like it better than Apple Music.

Pages open quickly, and Back takes you to the spot you scrolled to without loading everything again. Hide the window and
it stops drawing, which saves battery. Media keys, Control Center, AirPlay and widgets all work.

## Get Fonola

You need a Mac with **macOS 15 or later**. The glass look needs macOS 26.

**With [Homebrew](https://brew.sh)**, in Terminal:

```sh
brew install --cask bohdansusaiev/tap/echium
```

The app used to be called Echium, and 0.2.0, the current download, still says so. The next version will say Fonola. You
won't have to sign in again, and your settings and downloads stay where they are.

**Or download it** from the [latest release](https://github.com/bohdansusaiev/fonola/releases/latest): `apple-silicon`
for a Mac with an M chip, `intel` for an older one. Open the file and drag the app to Applications.

macOS will refuse to open the downloaded app the first time. Apple only checks apps from paid developer accounts, and
Fonola doesn't have one yet. Go to **System Settings › Privacy & Security**, scroll down and click **Open Anyway**. You
only do this once. Homebrew users don't see this, because the install removes macOS's download mark from the app.

<details>
<summary><b>Build it yourself</b></summary>

You need [Xcode](https://apps.apple.com/app/xcode/id497799835) 26 or later.

```sh
git clone https://github.com/bohdansusaiev/fonola.git
cd fonola
./scripts/package.sh --open
```

The app ends up in `dist`.
</details>

## First steps

1. Click **Sign In**. Google's own sign-in page opens, and after that your playlists and likes are in the sidebar. You
   can skip this if you only want to search.
2. Press <kbd>⌘</kbd> <kbd>F</kbd>, type a song or an artist, and click what you want to hear.
3. Closing the window doesn't stop the music. Click Fonola in the Dock to get the window back. There's also a menu bar
   player, off by default: **Show Fonola in the menu bar** in Settings.
4. <kbd>⌘</kbd> <kbd>,</kbd> opens Settings, where you can change the theme, move the player and choose what the sidebar
   shows.

## Features

| Listen | Browse | On your Mac |
| --- | --- | --- |
| Your playlists, likes, albums and artists | Home, Explore and search as you type | A floating mini player, and a menu bar player if you want one |
| Synced lyrics | Back and Forward with a two-finger swipe | Media keys, Control Center and AirPlay |
| Up Next, Autoplay and radio | Make and edit playlists | Desktop widgets |
| Podcasts that go on where you stopped, at their own speed | Follow podcasts and see new episodes | 15 seconds back and 30 on, in every player |
| Downloads for offline listening | Comments and related songs | A Dock icon that can move with the music |
| A sleep timer | Light and dark, with the player at the bottom, top or side | Runs in macOS's sandbox |

<img src="docs/images/dark-artist.png" width="49%" alt="An artist's page, with their top songs, latest video and videos">
<img src="docs/images/dark-now.png" width="49%" alt="Now Playing, with the cover's colours filling the window">

<sub>Screenshots from a signed-in account. Covers and photos belong to their artists and labels.</sub>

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

<sub>A dash means we couldn't find it mentioned. Based on each project's README and release notes in December 2026 (Kaset
0.16.1), and on press reports for the web app. If we got something wrong, please
[open an issue](https://github.com/bohdansusaiev/fonola/issues).</sub>

Kaset is the better choice right now if you need an equaliser, Siri or a language other than English. YouTube's own new
features reach the web app first.

### Speed

Fonola started from ytms, so that's what we compared it with, on the same Mac:

| | ytms 0.0.26 | Fonola |
| --- | --- | --- |
| Click to sound | 736 ms | **489 ms** |
| Playlists in the sidebar after opening | 1.05 s | **0.48 s** |
| Memory after visiting 12 pages | 243 MB | **144 MB** |

<sub>Measured in December 2026, before the first release. Click to sound used a simulated YouTube, so expect both to be slower
on a real connection. The test library was small, and a big one needs more memory. We haven't timed Kaset or the web app.</sub>

## Privacy

Your Google session is stored in the macOS Keychain and goes to Google and YouTube, nowhere else. Signing out deletes it
from your Mac. Fonola has no analytics and no server.

Lyrics come from [LRCLIB](https://lrclib.net). To find them, Fonola sends it the song's title, artist, album and length,
and nothing about you.

The app runs in macOS's sandbox, so it can reach the internet and your Music folder but not the rest of your files.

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

No, except for songs that YouTube only plays for Premium members.
</details>

<details>
<summary><b>Is this an official app?</b></summary>

No. YouTube and Google have nothing to do with it.
</details>

## Credits

Fonola is based on [ytms](https://github.com/kasvith/ytms) by Kasun Vithanage, and began as a fork of it. Thank you, Kasun!

Released under the [MIT License](LICENSE). YouTube Music is a trademark of Google LLC.
