<p align="center">
  <img src="assets/icon.png" width="128" height="128" alt="Cappuccino icon">
</p>

<h1 align="center">Cappuccino</h1>

<p align="center">
  Keep your Mac awake, one cup at a time.
</p>

<p align="center">
  <a href="https://github.com/oobagi/cappuccino-macos/releases/latest/download/Cappuccino.zip">Download</a> &middot;
  <a href="#settings">Settings</a> &middot;
  <a href="https://github.com/oobagi/cappuccino-macos/issues">Issues</a> &middot;
  <a href="LICENSE">License</a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-14.4%2B-blue" alt="macOS 14.4 or later">
  <img src="https://img.shields.io/badge/license-MIT-green" alt="MIT">
</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/panel-dark.png">
    <img src="assets/panel-light.png" width="364" alt="Cappuccino’s panel, with a cup of coffee that drains as time runs out">
  </picture>
</p>

Pour some time and your Mac stays awake until the cup is empty. The cup in the menu bar drains along with it.

## Install

[Download Cappuccino for Mac](https://github.com/oobagi/cappuccino-macos/releases/latest/download/Cappuccino.zip) · macOS 14.4 or later · Apple silicon and Intel

Unzip the download, drag **Cappuccino.app** into **Applications**, and open it.

## Using Cappuccino

- Click a time, or drag along the bar to pour exactly as much as you want. **∞** lasts until you stop it, and the menu bar shows a colored cup with ∞ beside it.
- Option-click the menu bar icon to start or stop.
- Cappuccino picks up where it left off if it restarts.

Closing a laptop’s lid still puts it to sleep, unless you turn on **Keep working with the lid closed** in Settings. It works while time is left and the laptop is plugged in. Unplug it with the lid closed and it goes to sleep, so it won’t run in your bag. To keep going without a charger, turn on **On battery too**. It stops at 20%. A closed laptop can get hot, so don’t put it in a bag with this on.

macOS only lets an administrator change what the lid does, so the first time you turn this on, it asks you to allow a small background helper in System Settings. Turning it off removes the helper.

## From a terminal

Great over SSH. There’s nothing to set up: open Cappuccino once, then in a new terminal or SSH session:

```sh
cappuccino 2h     # stay awake for a while, like 45m or 1h 30m
cappuccino on     # until you turn it off
cappuccino off    # let it sleep again
cappuccino        # see how long is left
```

It keeps going after you disconnect, and opens Cappuccino if it isn’t already open. Someone has to be logged in on that Mac, but the screen can be locked. Everything in Settings still applies.

It draws the cup from the panel, which drains as time runs out. `ssh mac cappuccino` works too. Scripts get one plain line instead. Over SSH, use `ssh mac "cappuccino | cat"` for that.

To make the command work, Cappuccino adds one line to `~/.zshenv`. Delete the line if you don’t want it, and it stays gone.

## Settings

Click the gear, or right-click the menu bar icon, and choose **Settings**.

- Choose your own times, and which one the start button uses.
- Stay awake whenever certain apps are open.
- Let the screen go dark while the Mac stays awake.
- Keep working with the lid closed, while plugged in or on battery too.
- Stop when the battery gets low.
- Show the time left in the menu bar as short, exact or not at all.
- Get a notification when time runs out.
- Pick a light or dark panel and any color.
- Set a keyboard shortcut that opens the panel from anywhere.
- Turn on **Launch at Login**.

macOS hides menu bar icons that don’t fit beside the notch. If Cappuccino’s icon goes missing, the shortcut still works, and so does opening the app again.

## Updates

Cappuccino checks GitHub at launch and once a day, which you can turn off. A dot on the menu bar icon means a new version is out. Click **Update** in the panel to download it, verify its signature, and restart.

## Build from source

Install the Xcode Command Line Tools, then run:

```sh
git clone https://github.com/oobagi/cappuccino-macos.git
cd cappuccino-macos
./build.sh --install
```

This builds Cappuccino for your Mac, copies it to `~/Applications`, and opens it. `./test.sh` runs the tests.

## More menu bar apps

[Mixy](https://github.com/oobagi/mixy-macos), a volume slider for every app and [Headroom](https://github.com/oobagi/headroom-macos), which shows what’s slowing your Mac down.
