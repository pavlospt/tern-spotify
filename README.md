# tern-spotify

A Tern widget that shows what Spotify is playing, with playback controls.

> Unofficial: not affiliated with, endorsed by, or connected to Spotify AB.

![The widget bar: Spotify logo, song and artist, play/pause and next](docs/bar.png)

![The card shown on hover: track, artist, album, position, playback buttons and volume](docs/card.png)

- **Bar:** `Title – Artist`; in the `bar` style it also draws track progress.
- **Card** (hover or click): state, track, artist, album, position, and
  Previous / Play-Pause / Next buttons plus a volume slider.
- **Icon buttons:** two small widgets, **Spotify: Play/Pause** (the icon follows
  the state) and **Spotify: Next**, for one-click control right after the song
  name. Also palette commands, `plugin.spotify.toggle` and `.next`, which you
  can bind to keys. Previous is on the card.
- Everything hides while Spotify isn't running. The plugin never launches it.

## Requirements

- macOS (it drives the Spotify desktop app through AppleScript).
- The Spotify desktop app.
- Tern with plugin support.

## Install

### 1. Install the plugin

In a Tern pane:

```sh
tern plugin install github.com/pavlospt/tern-spotify
tern plugin list   # should show: spotify 0.3.0 Spotify … ready
```

### 2. Add the widgets to the widget bar

A plugin can only offer widgets; you place them. Either way works:

- **From the UI:** open the command palette › **Edit widgets…** and add
  **Spotify**, **Spotify: Play/Pause** and **Spotify: Next**. Order them so the
  buttons come after **Spotify**.
- **From the shell:** this sets the whole bar in one go. It *replaces* the bar's
  current contents, so add your other widget ids to the list to keep them:

  ```sh
  tern ctl widgets set spotify/player spotify/toggle spotify/next
  ```

Start Spotify (the widgets stay hidden while it isn't running) and play
something.

### 3. Allow Tern to control Spotify

The first time the widget talks to Spotify, macOS asks whether Tern may control
it. Click **OK**. If you dismissed it, or the widget shows **Spotify error**,
enable it under System Settings › Privacy & Security › Automation › Tern ›
Spotify.

### Update and uninstall

```sh
tern plugin install github.com/pavlospt/tern-spotify --force   # update
tern plugin remove spotify                                      # uninstall
```

## Develop

```sh
git clone https://github.com/pavlospt/tern-spotify
tern plugin link tern-spotify   # reloads on every save
```

## How it works

A window-half plugin (`window.luau`). It runs `osascript` every 2 s while
Spotify runs (every 5 s while it doesn't), keeps the result in memory, and calls
`tern.chrome.refresh()`. Button and slider clicks arrive as `widget_action`
events and run the matching AppleScript command (`previous track`, `playpause`,
`next track`, `set sound volume to N`).

## Disclaimer

This is an independent, unofficial project. It is not affiliated with,
endorsed by, sponsored by, or connected to Spotify AB in any way.
"Spotify" and the Spotify logo are trademarks of Spotify AB; they are used
here only to identify the application the plugin works with. The logo
(`icons/spotify.svg`, from [Simple Icons](https://simpleicons.org)) is not
covered by this project's license and remains Spotify's.

## License

[MIT Non-Claude (MITNC)](LICENSE): the MIT license, plus a condition that
Anthropic's Claude models and products may not use the software (no training,
and no reading or processing it as context or to write code). This is a custom
license, not an OSI-approved open source one.
