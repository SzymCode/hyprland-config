# Hyprland Config

Personal **[Hyprland](https://hypr.land/)** config and related scripts.  
Paths assume the config lives under `~`.

## Release channels

| Channel | Tag pattern   | Config format | Hyprland        |
|---------|---------------|---------------|-----------------|
| `conf`  | `conf/vX.Y.Z` | `.conf`       | **&lt; 0.55**    |
| `lua`   | `lua/vX.Y.Z`  | `.lua`        | **≥ 0.55** *(soon)* |

Machine-readable target for the current checkout: [`compat.json`](./compat.json).

A future install/selector script will read `hyprctl version` and pick the matching release channel automatically.

## Structure

- `.config/hypr/` – Hyprland configuration (`.conf` on this channel)
- `.config/fish/` – Grind helpers (open IDE windows across workspaces)
- `scripts/` – Shared shell utilities

## Features

- Workspace layouts, keybindings, window rules, monitors, animations
- Grind scripts to open Cursor / Antigravity across workspaces 3–10
- Install script copies repo contents into `$HOME`

## Installation

```bash
git clone --branch conf/v1.0.0 https://github.com/SzymCode/hyprland-config ~/temp-hyprland-config
chmod +x ~/temp-hyprland-config/install.sh
~/temp-hyprland-config/install.sh
```

Or grab the latest `conf` release from [Releases](https://github.com/SzymCode/hyprland-config/releases).
