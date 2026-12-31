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

- **Light and quick.** Rust core, and the player needs no web engine. Pages you leave are unloaded, and unused memory goes back to Windows. Songs start while they are still downloading.
- **Looks good.** Material-style design with scalloped shapes, wavy seek bars and soft motion. The whole app takes its colors from the album that is playing.
- **Your music, your way.** Playlists, liked songs, daily mixes, local files, import and export.

## Features

| | |
|---|---|
| **Search** | Songs, albums and artists from YouTube Music, with suggestions, recent searches and filters. Add your own Spotify API keys for Spotify results too. |
| **Artist and album pages** | Top songs with play counts, albums, and every credited artist by name. Click an artist or an album anywhere to open it. |
| **Song credits** | Who performed, wrote and produced a song. |
| **Immersive player** | Eight themes and four layouts. The cover can be wavy, round or rounded, and the spectrum follows its edge in the cover's own colors. Synced lyrics with a timing control, an up-next queue, a sleep timer and a sound panel. True fullscreen (F11) that hides the controls when the mouse rests. |
| **Sound** | Six-band equalizer with 22 presets and your own, preamp, playback speed, pitch, volume normalization, crossfade and gapless playback, and an output device picker. |
| **Playlists** | Create, edit and pin playlists, and search for songs to add right inside one. Pick a cover photo or a generated design. Drag songs to reorder them, find and remove duplicates, hide songs in one playlist, and get recommended songs for it. |
| **Import and export** | Import from a YouTube or Spotify link, from Spotify through the built-in Exportify window, from a CSV, or from a share code. Export a playlist as a share code or a `.cloud` file. |
| **Daily mixes** | Six mixes every day, built from the songs you like and play. Dislike a song or exclude it from your taste profile and it stays out of your mixes. |
| **Smart shuffle and radio** | Mix recommended songs into a playlist, or start a radio from any song. |
| **New releases** | Albums and singles of this year and the last by the artists you play most. |
| **Mini player** | A small window that stays on top (Ctrl+M). |
| **Plugins** | Small scripts you install yourself. They run in a sandbox: no files, no internet, and only the permissions you approve. [Write one](#write-a-plugin). |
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

## Write a plugin

A plugin is a `.zip` with two files at its top level: `manifest.json` and `main.rhai`, a script in [Rhai](https://rhai.rs/book/), which looks a lot like JavaScript. [examples/skip-live](examples/skip-live) is a complete one. To install a plugin, open Settings, Plugins, turn on **Allow plugins**, then choose **Install from file**.

**manifest.json**

| Field | |
|---|---|
| `id` | 2 to 40 small letters, digits or dashes. Installing the same `id` replaces the plugin |
| `name`, `version`, `author`, `description` | shown to the user |
| `permissions` | any of `songs`, `control`, `notify` |
| `commands` | up to 8 `{id, title}`, shown behind the puzzle button in the player |
| `songCommands` | the same, shown in a song's menu; needs `songs` |

**Functions Cloudify calls.** Write only the ones you need. Code outside functions is not run.

| Function | When | Needs |
|---|---|---|
| `on_track(song)` | a song starts | `songs` |
| `on_playing(playing)` | play or pause | `songs` |
| `on_command(id)` | one of your `commands` is clicked | |
| `on_song_command(id, song)` | one of your `songCommands` is clicked | `songs` |

`song` has `title`, `artist`, `album`, `duration` (seconds) and `id` (empty for files on the computer).

**Functions you can call**

| Function | Needs |
|---|---|
| `play()`, `pause()`, `next()`, `previous()`, `seek(seconds)`, `volume(0.0 to 1.0)` | `control` |
| `notify(text)`: a short message, shown with the plugin's name | `notify` |
| `save(key, value)`, `load(key)`: text, numbers and true/false; `load` gives `()` if there is nothing | |

**Limits.** A plugin cannot reach files, the internet, other programs, the library or the settings. One call may take 0.2 seconds and 300,000 steps. Text may be 4 KB, lists 1,000 items, and storage 100 values of 1 KB. More than 20 actions in 10 seconds, a limit reached, or three errors in a row turns the plugin off and shows why in Settings.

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
