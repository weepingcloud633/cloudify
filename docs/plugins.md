# Cloudify plugins

A plugin is a `.zip` with two files at its top level:

- `manifest.json`: its name, what it may do, and its menu entries
- `main.rhai`: the script, in [Rhai](https://rhai.rs/book/), which looks a lot like JavaScript

[examples/skip-live](../examples/skip-live) is a complete one. To install a plugin: Settings, Plugins, turn on
**Allow plugins**, then **Install from file**.

## manifest.json

| Field | |
|---|---|
| `id` | 2 to 40 small letters, digits or dashes. Installing the same `id` replaces the plugin |
| `name`, `version`, `author`, `description` | shown to the user |
| `permissions` | any of `songs`, `control`, `notify` |
| `commands` | up to 8 `{id, title}`, shown behind the puzzle button in the player |
| `songCommands` | the same, shown in a song's menu; needs `songs` |

## What Cloudify calls

Write only the ones you need. Code outside functions is not run.

| Function | When | Needs |
|---|---|---|
| `on_track(song)` | a song starts | `songs` |
| `on_playing(playing)` | play or pause | `songs` |
| `on_command(id)` | one of your `commands` is clicked | |
| `on_song_command(id, song)` | one of your `songCommands` is clicked | `songs` |

`song` has `title`, `artist`, `album`, `duration` (seconds) and `id` (empty for files on the computer).

## What you can call

| Function | Needs |
|---|---|
| `play()`, `pause()`, `next()`, `previous()`, `seek(seconds)`, `volume(0.0 to 1.0)` | `control` |
| `notify(text)`: a short message, shown with the plugin's name | `notify` |
| `save(key, value)`, `load(key)`: text, numbers and true/false; `load` gives `()` if there is nothing | |

## Limits

There is no way to reach files, the internet, other programs, the library or the settings. One call may take
0.2 seconds and 300,000 steps, text may be 4 KB, lists 1,000 items, and storage 100 values of 1 KB. More than
20 actions in 10 seconds, a limit reached, or three errors in a row turns the plugin off and shows why in Settings.
