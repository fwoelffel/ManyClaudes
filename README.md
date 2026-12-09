<div align="center">

<img src="design/logo/app-icon-256.png" alt="ManyClaudes app icon" width="128" height="128">

# ManyClaudes

**Run several Claude Desktop accounts side by side on your Mac.**<br>
Work and personal, client A and client B: one click, separate sign-ins, no logging out.

[![macOS 15+](https://img.shields.io/badge/macOS-15%2B-111?logo=apple&logoColor=white)](#download)
[![Universal: Apple silicon and Intel](https://img.shields.io/badge/universal-Apple%20silicon%20%2B%20Intel-555)](#download)
[![Dependencies: none](https://img.shields.io/badge/dependencies-none-2A9F94)](Package.swift)
[![Network access: update check only](https://img.shields.io/badge/network%20access-update%20check%20only-7C83F7)](#privacy-and-safety)
[![License: MIT](https://img.shields.io/badge/license-MIT-33365A)](LICENSE)

[**Download**](../../releases/latest) · [Features](#features) · [How it works](#how-it-works) · [FAQ](#faq)

</div>

<p align="center"><img src="design/screenshot.png" alt="The ManyClaudes picker with three profiles and their plan usage" width="560"></p>

---

## Why

Claude Desktop holds one account at a time. If you use Claude for work and for yourself, switching means signing out, signing back in, and losing your settings and MCP servers along the way.

ManyClaudes gives each account its own space. Pick a profile and Claude opens on that account, with its own sign-in, settings and connectors. Open a second one and both run at the same time.

## Features

- **True side-by-side accounts.** Every profile is a separate Claude Desktop instance with its own sign-in, settings and `claude_desktop_config.json`.
- **Instant switching.** Click a profile or press <kbd>⌘1</kbd>…<kbd>⌘9</kbd>. A profile that is already open comes to the front instead of starting twice.
- **Plan limits at a glance.** Each profile shows how much of its account's session (5 h) and weekly limits is used, so you know which account still has room before you open it.
- **Always in reach.** A menu bar icon lists every profile with its usage, to open or switch in two clicks. Hide the Dock icon to keep ManyClaudes in the menu bar only, and start it at login.
- **Recognisable at a glance.** Give each profile a name, an emoji and a color. Running profiles show a green dot and how long they have been open.
- **Your main account stays untouched.** The *Default* profile opens Claude on its regular data, exactly as before you installed this app.
- **Launch from anywhere.** A URL scheme and command-line flag let Raycast, Alfred, Shortcuts or a Dock alias open a profile directly.
- **Separate Claude Code config** *(experimental)*. Optionally give a profile its own `~/.claude` for the Code tab.
- **Native and tiny.** SwiftUI, about 1,700 lines of code, no third-party dependencies.

## Privacy and safety

ManyClaudes is a launcher, nothing more. It is small enough to read in one sitting, and every release is built from this source by a public GitHub Actions workflow.

- **No network access, except an update check you ask for.** No telemetry, no analytics. The one request the app can make asks GitHub for the latest release: when you choose **Check for Updates…**, or once a day if you turn on **Check for updates automatically** in Settings (off by default). It sends nothing about you or your profiles.
- **Never touches your credentials or conversations.** The only file it reads from Claude's data is `plan-usage-history.json`, the usage percentages Claude Desktop records itself.
- **Doesn't modify Claude.** No patching, no injected code. It starts the Claude Desktop you already have, with a standard Electron option.
- **Everything stays on your Mac**, in one folder you can inspect or delete (see [Storage](#storage)).
- **Deleting a profile moves its folder to the Trash**, so a mistake can be undone.

## Download

**Requirements:** macOS 15 or later and [Claude Desktop](https://claude.ai/download).

1. Download [`ManyClaudes.dmg`](../../releases/latest/download/ManyClaudes.dmg) from the [latest release](../../releases/latest). It is a universal app, for Apple silicon and Intel.
2. Open it and drag **ManyClaudes** onto the **Applications** folder next to it. A `ManyClaudes.zip` of the same app is attached too.
3. The app is signed ad hoc, not notarized by Apple, so macOS blocks the first launch. Open it once, then go to **System Settings → Privacy & Security** and click **Open Anyway**. Or clear the quarantine flag:

   ```bash
   xattr -dr com.apple.quarantine "/Applications/ManyClaudes.app"
   ```

Open **ManyClaudes**: a *Default* profile is ready. Add a profile, open it, and sign in once with the other account.

Want the newest changes before they are released? The [`edge` pre-release](../../releases/tag/edge) is rebuilt from every push to `main`. Pull request builds leave the same disk image and zip as a `ManyClaudes` artifact on their [Actions](../../actions) run.

<details>
<summary><b>Build from source instead</b></summary>

Needs the Swift toolchain (Xcode, or just the Command Line Tools: `xcode-select --install`).

```bash
./scripts/build-app.sh --install
```

This builds `build/ManyClaudes.app`, signs it ad hoc, and copies it to `/Applications`. Without `--install`, it only builds.

| Option | Effect |
| --- | --- |
| `--universal` | Builds for Apple silicon and Intel |
| `--zip` | Also writes `build/ManyClaudes.zip` |
| `--dmg` | Also writes `build/ManyClaudes.dmg`, to drag the app onto Applications (needs `python3`: installs [dmgbuild](https://github.com/dmgbuild/dmgbuild) into `build/` on first use) |
| `VERSION=1.2.3` | Sets the app's version |

</details>

<details>
<summary><b>Updating</b></summary>

1. Quit ManyClaudes (your Claude windows can stay open).
2. Download the latest release and replace `/Applications/ManyClaudes.app`, as above. From source: `git pull`, then `./scripts/build-app.sh --install`.

Your profiles, their sign-ins and settings live in `~/Library/Application Support/ManyClaudes` and are kept.

If the Dock or Finder still shows the old icon, restart the Dock: `killall Dock`.

</details>

<details>
<summary><b>Uninstalling</b></summary>

1. Delete `/Applications/ManyClaudes.app`.
2. To also remove every added profile and its sign-in, delete `~/Library/Application Support/ManyClaudes`.

Your *Default* profile is Claude's own data and is not affected.

</details>

## Usage

| Action | How |
| --- | --- |
| Open a profile | Click it, or press <kbd>⌘1</kbd>…<kbd>⌘9</kbd> |
| Move the selection | <kbd>↑</kbd> <kbd>↓</kbd> <kbd>←</kbd> <kbd>→</kbd>, then <kbd>Return</kbd> to open |
| See when the plan usage was read | Hover a profile |
| Add a profile | **Add Profile**, then choose a name, an emoji and a color |
| Edit, reveal or delete | Right-click the profile |
| Change settings | **ManyClaudes → Settings…** (<kbd>⌘,</kbd>) |
| Look for a new version | **ManyClaudes → Check for Updates…**, also in the menu bar menu and in Settings |

### Menu bar

The ManyClaudes icon in the menu bar lists your profiles. Under each name: whether it is running, for how long, and its plan usage.

| Action | How |
| --- | --- |
| Open or switch to a profile | Choose it |
| Quit a running profile | Hold <kbd>⌥</kbd>: its item turns into **Quit** |
| Hide the other Claude windows when switching | Turn on **Hide other profiles when switching** in Settings. Hold <kbd>⇧</kbd> while choosing a profile to do the opposite, once |
| Open the picker | **Show Picker**, or open ManyClaudes again from the Dock, Finder or Spotlight |

In Settings, **Hide Dock icon** keeps ManyClaudes in the menu bar only: it then starts without the picker, which suits **Open at login**. Closing the picker no longer quits the app while the menu bar icon shows. **Close the picker after opening a profile** turns the picker into a one-shot launcher; without the menu bar icon, it quits the app, as before.

### Plan limits

Under each profile: how much of its account's session limit (5 h) and weekly limit (7 days) is used. ManyClaudes reads them from `plan-usage-history.json`, which Claude Desktop writes in the profile's data folder every few hours at most, so a value can be a few hours old. A limit whose window has ended since that reading shows “—”.

### Open a profile from other apps

Skip the picker entirely, for Raycast, Alfred, Shortcuts or a Dock alias:

```bash
open "manyclaudes://open?profile=Personal"
open -a "ManyClaudes" --args --profile Personal
```

`profile` takes a profile name (case-insensitive) or its id.

## How it works

Claude Desktop is built on Electron, and Electron accepts `--user-data-dir=<folder>`. Each added profile is a folder: Claude started with it is a fully separate instance, with its own sign-in, settings and MCP servers.

- The **Default** profile starts Claude normally, on its regular data. Keep your main account there.
- Every profile you add is **isolated**. Its data lives in its own folder and you sign in once, on first start.
- To know which profiles are running, the app reads the command line of open Claude processes and matches their data folder.

### Claude Code (Code tab)

All instances share `~/.claude` (memory, skills, settings) by default. Turn on **Separate Claude Code config** for an isolated profile to start it with `CLAUDE_CONFIG_DIR` pointing at its own folder. This is experimental: it relies on the Code tab honouring that variable.

### Storage

| What | Where |
| --- | --- |
| Profile list | `~/Library/Application Support/ManyClaudes/profiles.json` |
| Isolated Claude data | `~/Library/Application Support/ManyClaudes/profiles/<id>/desktop` |
| Separate Claude Code config | `~/Library/Application Support/ManyClaudes/profiles/<id>/claude-code` |

## FAQ

<details>
<summary><b>Is it safe to use with my real account?</b></summary>

Yes. The app never reads or stores your credentials, and its only network request is the update check, when you ask for it. Each profile signs in through Claude Desktop itself, as usual. Your existing account stays in the *Default* profile, untouched.

</details>

<details>
<summary><b>Why does macOS block the first launch?</b></summary>

Notarization needs a paid Apple developer account, and this is a free side project. The app is signed ad hoc instead. Every release is built by the public [Build workflow](.github/workflows/build.yml) from this source, and you can build it yourself in a few seconds if you prefer.

</details>

<details>
<summary><b>Could a Claude update break it?</b></summary>

Possibly. `--user-data-dir` is a standard Electron option, not a documented Claude Desktop feature, so a future release could change how it behaves. Plan limits rely on a file Claude writes for itself, which could change too. Your data is not lost either way: it stays in the profile folders.

</details>

<details>
<summary><b>Why do all instances share the same Dock icon?</b></summary>

They are all the same Claude Desktop app. The emoji and color in the picker are the way to tell profiles apart.

</details>

## Development

```bash
swift run
```

Set `MANYCLAUDES_HOME` to try the app without touching your real profiles:

```bash
MANYCLAUDES_HOME=/tmp/profiles-test swift run
```

The app icon and its sources live in [`design/logo/`](design/logo/), with how to regenerate them. The disk image background is drawn by [`design/dmg/generate.swift`](design/dmg/generate.swift): `swift design/dmg/generate.swift`.

### Releasing

Push a tag `vX.Y.Z`: the **Build** workflow builds the app with version `X.Y.Z` and publishes a GitHub release with the disk image and the zip attached. Every push to `main` replaces the `edge` pre-release instead, which is never marked latest.

```bash
git tag v0.2.0
```

```bash
git push origin v0.2.0
```

Issues and pull requests are welcome.

## License

[MIT](LICENSE). Free to use, modify and share.

---

<sub>ManyClaudes is an independent open-source project. It is not affiliated with, endorsed by, or sponsored by Anthropic. Claude is a trademark of Anthropic.</sub>
