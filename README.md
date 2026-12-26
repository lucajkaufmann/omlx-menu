# OMLXMenu

[![test](https://github.com/lucajkaufmann/omlx-menu/actions/workflows/test.yml/badge.svg)](https://github.com/lucajkaufmann/omlx-menu/actions/workflows/test.yml)

Menu bar app for people who run local models with [oMLX](https://github.com/jundot/omlx) on a Mac.

<img src="docs/home.png" width="340" alt="Main window with the model, its speed and memory, and tiles for processor, graphics, memory and network">

I wanted to see at a glance if my model is loaded, how fast it answers and what it does to my memory, without opening a
dashboard. It started as four small status items and is now one window.

- Turn oMLX on and off, or only free the memory of the model
- Speed of the last answers, memory use and total number of answers
- Processor, graphics, memory and network, with details on click
- Choose which numbers the menu bar shows

This is not an official oMLX app. oMLX has a menu bar app of its own.

## Requirements

- Apple silicon and macOS 15 or newer. Liquid Glass needs macOS 26, older versions get the standard blur.
- oMLX installed with Homebrew and started once with `brew services start omlx`

## Install

1. Download the DMG from the [latest release](https://github.com/lucajkaufmann/omlx-menu/releases/latest), open it and
   drag OMLXMenu to Applications.
2. Open the app. macOS blocks it the first time, because it is not notarized. That needs a paid Apple developer account.
3. Go to System Settings > Privacy & Security, scroll down and click "Open Anyway".

macOS cannot check this app for you, so only do this if you trust it. You can also build it yourself, which needs
Xcode 26 or newer and shows no warning:

```sh
git clone https://github.com/lucajkaufmann/omlx-menu
cd omlx-menu
./build.sh
```

This puts the app into `~/Applications`.

## Privacy

The app has no analytics and talks only to the oMLX server on `127.0.0.1`. For that it reads the API key from
`~/.omlx/settings.json`. The key is never stored or logged. Speed values come from the oMLX log in `~/.omlx/logs`.

## Limits

- Only the Homebrew service can be turned on and off, not the oMLX desktop app.
- "Open Chat" may ask for your oMLX API key the first time.

## Development

```sh
swift test
./build.sh --snapshot   # pictures of every page in build/snapshots
```

## License

[MIT](LICENSE). Icons from Lucide, see [THIRD_PARTY.md](THIRD_PARTY.md).
