# Hyprland Config

Personal **[Hyprland](https://hypr.land/)** config and related scripts.  
Paths assume the config lives under `~`.

This checkout is the **`lua`** channel and expects **ML4W** files already present in `~/.config/hypr` (`conf/autostart.lua`, `colors.lua`, `conf/ml4w.lua`, …). Machine-readable target: [`compat.json`](./compat.json).

## Release channels

| Channel | Tag pattern   | Config format | Hyprland     |
|---------|---------------|---------------|--------------|
| `conf`  | `conf/vX.Y.Z` | `.conf`       | **&lt; 0.55** |
| `lua`   | `lua/vX.Y.Z`  | `.lua`        | **≥ 0.55**   |

`main` follows the **lua** channel. On Hyprland &lt; 0.55 install from a `conf` release.

## Installation

```bash
# Detect Hyprland version automatically
curl -fsSL https://raw.githubusercontent.com/SzymCode/hyprland-config/main/install.sh | bash -s -- auto

# Hyprland >= 0.55  (.lua)
curl -fsSL https://raw.githubusercontent.com/SzymCode/hyprland-config/main/install.sh | bash -s -- lua

# Hyprland < 0.55   (.conf)
curl -fsSL https://raw.githubusercontent.com/SzymCode/hyprland-config/main/install.sh | bash -s -- conf
```

Pin a version, skip the prompt, or preview:

```bash
curl -fsSL https://raw.githubusercontent.com/SzymCode/hyprland-config/main/install.sh | bash -s -- lua 1.1.1 --yes
./install.sh auto --dry-run
```

The installer backs up overwritten files to `~/.local/share/hyprland-config/backups/`, copies only config paths, and appends the grind source to `config.fish` when needed.

Machine files stay outside the shared default and are kept when they already exist:

- `~/.config/hypr/input-devices.lua` — touchpad device names
- `~/.config/fish/grind_projects.fish` — personal grind project list
- `~/.config/hypr/conf/monitor.lua` — selected monitor profile, including this laptop's `eDP-1` `1920x1080@144`

Shared `input.lua` keeps generic touchpad settings such as `disable_while_typing`. Shared `conf/monitor.lua` stays on `default.lua` (`preferred`).

Overlay binds need the packages in [`packages.txt`](./packages.txt): `hypridle`, `hyprlock`, `flameshot`, `hyprpicker`, `brightnessctl`, `playerctl`, `kitty`, `cliphist`, `wl-clipboard`, `rofi`, `grim`, `slurp`, `imagemagick`, `tesseract` with the `pol` and `eng` data, `wf-recorder`, `hyprsunset`, `jq`, `libnotify`, `restic`.

## Keybindings

| Bind | Action |
|------|--------|
| `SUPER + S` | flameshot |
| `SUPER + V` | clipboard history with image previews (`Alt + D` delete entry, `Alt + X` clear all) |
| `SUPER + SHIFT + S` | select an area and copy its text (OCR) |
| `SUPER + ALT + R` | start / stop screen recording |
| `SUPER + ALT + SHIFT + R` | record a selected area |
| `SUPER + SHIFT + N` | toggle night mode |
| `SUPER + ALT + P` | reopen saved projects |
| `SUPER + 1`…`0` | open workspace; again on the current one returns to the previous |
| `SUPER + SHIFT + V` | toggle floating |
| `ALT + Tab` | cycle windows |
| `SUPER + ALT + C` / `A` | grind Cursor / Antigravity |
| `SUPER + ALT + SHIFT + C` / `A` | close grind windows |
| Super + \` | open grind panel |
| `SUPER + SHIFT + D` | show `hyprctl configerrors` |
| `SUPER + CTRL + L` | lock screen |
| `SUPER + SHIFT + RETURN` | scratchpad terminal |
| `SUPER + P` | pick a color |
| `SUPER + T` | open kitty |
| `SUPER + C` | open Cursor |
| lid close | lock screen and blank the display (desk unlocked remote mode: blank only) |
| lid open | restore the display |

## Structure

- `.config/hypr/` – Hyprland Lua configuration
- `.config/fish/` – Grind helpers
- `.config/waybar/` – Grind/desk modules and Lua workspace switching
- `scripts/` – Shared shell utilities and `check-scripts.py`, which finds shortcuts to missing scripts (CI runs it; `--installed` checks this computer)
- `.local/bin/`, `.config/systemd/user/` – Wrappers and user units
- `packages.txt` – Packages required by overlay binds

## Features

- Workspace layouts, keybindings, window rules, monitors, animations
- Blur-aware decorations, waybar layer rules, no-blur rules for browsers/office
- Refresh rate, blur and shadows stay the same when the charger is disconnected, including after GTK claims the background-effect protocol
- Gaps `2` / `3`, touchpad disabled while typing, lid close locks the session and blanks the panel with brightness 0; in desk's remote mode the closed lid does not suspend, and in its unlocked mode it does not lock either
- Idle: dim to 10% after 8 min, lock after 10, blank with brightness 0 after 11, suspend after 30 min on battery or 2 h on the charger. The lid, hypridle and desk's `/ekran` share one saved brightness (`scripts/panel-blank.sh`)
- A key or the mouse wakes a panel that is off through DPMS
- Floating helper windows, scratchpad terminal that follows the ML4W terminal
- Optional laptop panel profile `eDP-1` `1920x1080@144`; the shared monitor default remains `preferred`
- Installer copies `hypridle.conf` / `hyprlock.conf`, wires `custom/desk` into Waybar themes that already show grind, and on the Lua channel switches Waybar workspaces to `ext/workspaces`
- Lua grind + workspace swap (`grind` detects already open IDE projects and shows the waybar widget; `grind-c` / `grind-a` still launch them)
- Installer makes ML4W start `swaync` through its user service, so D-Bus does not launch a second copy
- With the Astrill VPN client installed, `astrill-resume.service` asks a running Astrill to reconnect after sleep
- Open Cursor / Antigravity project windows are saved and reopened on the same workspaces after a restart (`scripts/session.py`)
- Night mode: 4500 K from 20:00 to 7:00 (`hyprsunset.conf`)
- Recordings go to `~/Videos/Recordings`; a red dot in Waybar shows the time, and a click on it stops any recording
- A warning with the biggest projects and programs when less than 10% of memory is free (`scripts/ram-watch.sh`)
- Encrypted daily backup with restic, off until it is [set up](#backup)
- With Astrill installed, small wrappers in `~/.local/bin` keep `file` from crashing on every clipboard copy
- `install.sh auto|lua|conf` pulls the matching GitHub release

## Backup

```bash
~/.config/hypr/scripts/backup.sh setup sftp:my-server:backups/laptop   # or a path on an external disk
~/.config/hypr/scripts/backup.sh run
~/.config/hypr/scripts/backup.sh restic snapshots
~/.config/hypr/scripts/backup.sh restic restore latest --target ~/restored --include ~/.ssh
```

`setup` creates the repository, a random password in `~/.config/hyprland-config/backup-password` and a timer that runs daily at 20:00.
**Keep a copy of that password outside this computer.** Without it the backup cannot be opened.

It covers `~/projects`, `~/.config`, `~/.ssh`, keyrings, documents and package lists, without `node_modules`, build output, browser
and IDE caches or IDE chat history. Add more paths with `BACKUP_EXTRA` in `~/.config/hyprland-config/backup.env`.
It keeps 7 daily, 4 weekly and 6 monthly copies, and shows a notification after 3 days without a successful one.

## Desk

<details>
<summary>Hyprland-side hooks for <a href="https://github.com/SzymCode/hyprland-desk">hyprland-desk</a>: grind window state and a Waybar module for remote mode, jobs and approvals.</summary>

[`hyprland-desk`](https://github.com/SzymCode/hyprland-desk) is a separate repo in `~/projects/hyprland-desk`, symlinked to `~/.local/share/desk` and `~/.local/bin/desk`. Its command is still `desk`: a local JSON CLI that lets agents and a chat bot drive this desktop.

This repo provides the Hyprland side:

- `grind.lua` also writes `~/.cache/hyprland-config/grind-state.json` (`version`, `updated_at`,
  `windows[]` with `address`, `ws`, `class`, `project`, `label`, `remote_host`); `grind-map.txt`
  and `grind-windows` keep their old format for the panel and waybar.
- `.config/waybar/desk-module.json` shows remote mode, running jobs and pending approvals
  (script linked by desk as `~/.config/hypr/scripts/desk-status.sh`). Left click toggles remote
  mode immediately. Right click toggles unlocked mode without screen lock. While the mode is off,
  phone commands stay blocked. The module stays visible while remote mode is off. The installer
  adds `"custom/desk"` to Waybar themes that already include `custom/grind`.

Install it with `~/projects/hyprland-desk/install.sh` (links, example configs, user units; nothing is
enabled). Decisions, risk levels and the command table are in the hyprland-desk README; remote access setup
is in `docs/desk-remote-hardening.md` there.

</details>
