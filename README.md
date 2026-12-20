<p align="center"><img src=".github/assets/icon.png" width="128" alt="ToadDeck icon"></p>

<h1 align="center">ToadDeck</h1>

<p align="center"><b>Give your mouse's extra buttons new jobs on a Mac, with no permissions needed.</b><br>
Built for the Portronics Toad; works with any mouse that has a wheel click or thumb buttons.</p>

<p align="center">
<a href="https://github.com/sponsors/javedh-dev"><img src="https://img.shields.io/github/sponsors/javedh-dev?label=Sponsor&logo=githubsponsors" alt="Sponsor"></a>
</p>

<p align="center">
<a href="https://github.com/javedh-dev/ToadDeck/releases/latest">Download</a> ·
<a href="#install">Install</a> ·
<a href="#how-to-use">How to use</a> ·
<a href="#features">Features</a> ·
<a href="#faq">FAQ</a>
</p>

```sh
brew install --cask javedh-dev/tap/toaddeck
```

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/assets/main-dark.png">
  <img src=".github/assets/main-light.png" alt="ToadDeck window: capture space and button list on the left, actions on the right">
</picture>

## How to use

1. Click in the capture space with the mouse button you want to change.
2. Choose **Click** or **Double click** for that button.
3. Pick an action, app, shortcut or link.

To give one app its own setup, use **Add app** at the top.

## Features

- **No permissions by default.** No Input Monitoring and no network access.
- **Optional full mode.** Adds keyboard shortcuts, workspaces, minimise/maximise, browsing and editing actions, playback and brightness, and replaces the normal click.
- **Works with any mouse.** The button list follows the connected mouse.
- **Actions.** Mission Control, App Exposé, Show Desktop, Apps, last app, hide or quit app, screenshot tools, lock, sleep display, screen saver, volume, or open an app, file or link.
- **Click and double click.** Each button can do one thing for each. The double-click speed is adjustable in Settings.
- **Per-app setups.** Give buttons different actions in specific apps.
- **Menu bar app.** Close the window and your buttons keep working.

<p align="center"><img src=".github/assets/settings.png" width="800" alt="ToadDeck settings: general, double-click speed, full mode and connected mice"></p>

## Install

Needs macOS 14 or later on an Apple silicon Mac.

### Homebrew

```sh
brew install --cask javedh-dev/tap/toaddeck
```

Update with `brew upgrade`.

### Download

1. Download the latest `ToadDeck-x.y.z.zip` from [Releases](https://github.com/javedh-dev/ToadDeck/releases).
2. Unzip it and move `ToadDeck.app` into Applications.
3. Open it. ToadDeck isn't notarized by Apple, so macOS blocks it the first time: go to **System Settings → Privacy & Security** and click **Open Anyway**.

## FAQ

**What does full mode need?** On macOS 27.3, add ToadDeck under **Privacy & Security → System & App Protection Override** (earlier: **Accessibility**). Override gives an app full control of your Mac, so turn full mode on only if you accept that. Turning it off stops ToadDeck using the permission; remove ToadDeck in System Settings to withdraw it.

**Why does a button's normal click still happen?** Without full mode ToadDeck can only watch for the press.

**Can it run my own automation?** Make it in the Shortcuts app and use the link `shortcuts://run-shortcut?name=YourShortcut`.

**Does it affect my other mice?** Yes, every mouse with these buttons triggers the actions.

**The DPI button does nothing.** It's handled inside the mouse and macOS never sees it.

**Lock screen stopped working.** It uses a private macOS call that an update could remove. Use Sleep display instead.

**Where is my setup saved?** `~/Library/Application Support/ToadDeck/config.json`.

## Build it yourself

```sh
git clone https://github.com/javedh-dev/ToadDeck.git && cd ToadDeck
Scripts/make-cert.sh   # once: a local signing certificate, so the signature stays the same
swift test             # unit tests
Scripts/build.sh       # builds build/ToadDeck.app
open build/ToadDeck.app
```

You only need Xcode or the Command Line Tools.

```
Sources/ToadCore/     Logic with no UI: button watcher, actions, config
Sources/ToadDeck/     SwiftUI app: window, capture space, action list, menu bar, icon drawn in code
Tests/                Unit tests (Swift Testing)
Resources/Info.plist  Bundle info (version and repo are filled in by the build)
Scripts/              build.sh, make-cert.sh, make-cask.sh
.github/              workflows (CI, Release, Pages), funding, README images
site/                 the web page, published with GitHub Pages
.version              current version
docs/design/          Early design notes and the hardware probe
```

## Releasing

Releases are built by GitHub Actions. `.version` holds the current version.

- Every push and pull request is built and tested by CI.
- To ship a version, open **Actions → Release → Run workflow** and pick patch, minor or major (or none to ship `.version` as it is). The workflow tests and builds the app. If that passes, it bumps `.version`, tags the commit and publishes the release with the zip and its checksum.
- Optional but recommended: run `Scripts/make-cert.sh --ci` once and add the two secrets it prints. Every release is then signed with the same certificate.
- Optional: add a `TAP_TOKEN` secret to update a Homebrew cask in `<owner>/homebrew-tap` automatically.

## How it was made

The code was written with Claude, Anthropic's AI assistant. A human designed the app, steered every change, and tested it on a real mouse.

## Support

If ToadDeck is useful to you, a [sponsorship](https://github.com/sponsors/javedh-dev) helps keep it going.

## License

MIT © Javed Hussain
