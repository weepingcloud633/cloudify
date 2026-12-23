<p align="center">
  <img src="docs/logo.png" width="120" alt="Cloudify logo">
</p>

<h1 align="center">Cloudify</h1>

<p align="center">
  A fast, light music player for Windows. Search YouTube Music, play instantly, and keep your playlists.<br>
  Built in Rust with a Qt Quick interface, by <b>weepingcloud</b>.
</p>

<p align="center">
  <img src="docs/screenshots/home.png" width="760" alt="Cloudify home screen">
</p>

## Why Cloudify

- **Light and quick.** Rust core, no web view and no media framework. It idles at a few megabytes and plays on about 1 % CPU. Songs start while they are still downloading.
- **Looks good.** Material-style design with scalloped shapes, wavy seek bars and soft motion. The whole app takes its colors from the album that is playing.
- **Your music, your way.** Playlists, liked songs, daily mixes, local files, import and export.

## Features

| | |
|---|---|
| **Search** | Songs, albums and artists from YouTube Music, with suggestions, recent searches and filters. Add your own Spotify API keys for Spotify results too. |
| **Artist and album pages** | Top songs and albums for any artist; open an album to play it. |
| **Immersive player** | Full-window player with a spectrum ring around the cover, a blurred backdrop in the cover's colors, synced lyrics, an up-next queue, a sleep timer and a sound panel. True fullscreen (F11) that hides the controls when the mouse rests. |
| **Sound** | Six-band equalizer with 22 presets and your own, preamp, playback speed, pitch, volume normalization, crossfade and gapless playback, and an output device picker. |
| **Playlists** | Create, edit and pin playlists, and search for songs to add right inside one. Pick a cover photo or a generated design. Find and remove duplicates, hide songs in one playlist. |
| **Import and export** | Import from a YouTube or Spotify link, from Spotify through the built-in Exportify window, from a CSV, or from a share code. Export a playlist as a share code or a `.cloud` file. |
| **Daily mixes** | Six mixes every day, built from the songs you like and play. Dislike a song or exclude it from your taste profile and it stays out of your mixes. |
| **New releases** | Albums and singles of this year and the last by the artists you play most. |
| **Mini player** | A small window that stays on top (Ctrl+M). |
| **Plugins** | Small scripts you install yourself. They run in a sandbox: no files, no internet, and only the permissions you approve. [Write one](docs/plugins.md). |
| **Stats** | Listening time, the last 14 days, top songs and top artists. |
| **Local files** | Scan your Music folder (or any folder) and play mp3, flac, ogg, wav and m4a files. |
| **Offline mode** | Plays only what is downloaded or on your computer. |
| **Everywhere in Windows** | Notification-area icon, taskbar buttons, open on startup, media keys and the Windows media overlay, optional Discord Rich Presence. |
| **Themes and languages** | 58 color themes (dark, light, AMOLED) or follow the album art. English, Spanish, French, German, Portuguese, Russian and Arabic. |
| **Auto-update** | Checks GitHub for a new version and installs it for you. |

<p align="center">
  <img src="docs/screenshots/lyrics.png" width="380" alt="Synced lyrics">
  <img src="docs/screenshots/equalizer.png" width="380" alt="Equalizer">
</p>
<p align="center">
  <img src="docs/screenshots/playlists.png" width="380" alt="Playlists">
  <img src="docs/screenshots/playlist.png" width="380" alt="A playlist">
</p>

## Install

1. Download `Cloudify-Setup-<version>.exe` from the [latest release](../../releases/latest).
2. Run it. No administrator rights are needed.
3. After that, Cloudify updates itself.

Windows may show a SmartScreen warning because the installer is not code-signed yet. Choose **More info**, then **Run anyway**.

## Build from source

You need Rust, Qt 6.10 (MSVC 2022 64-bit) and Inno Setup 6.

```powershell
$env:QMAKE = "C:\Qt\6.10.3\msvc2022_64\bin\qmake.exe"
$env:Path = "C:\Qt\6.10.3\msvc2022_64\bin;$env:Path"
cargo run --release
powershell -File tools\stage.ps1        # builds and prepares the installer folder
```

## Publishing an update

Set your repository in `REPO` (top of `src/update.rs`), sign in with the GitHub CLI (`gh auth login`), then:

```powershell
powershell -File tools\release.ps1 -Version 0.17.0 -Notes "What changed"
```

This builds the installer, writes its SHA-256, and creates the release. Installed copies offer the update on their next start and check the checksum before installing.

## Credits

- Interface design and shaders from Swiftify by shred0s (GPL-3.0).
- Songs come from YouTube Music through [yt-dlp](https://github.com/yt-dlp/yt-dlp). Lyrics come from [lrclib.net](https://lrclib.net).
- Fonts: Google Sans Flex and Material Icons.

## License

GPL-3.0-or-later. See [LICENSE](LICENSE).
