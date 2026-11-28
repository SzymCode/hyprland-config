# Hyprland Config

Personal **[Hyprland](https://hypr.land/)** config and related scripts.  
Paths assume the config lives under `~`.

## Release channels

| Channel | Tag pattern   | Config format | Hyprland     |
|---------|---------------|---------------|--------------|
| `conf`  | `conf/vX.Y.Z` | `.conf`       | **&lt; 0.55** |
| `lua`   | `lua/vX.Y.Z`  | `.lua`        | **≥ 0.55**   |

This checkout is the **`lua`** channel. Machine-readable target: [`compat.json`](./compat.json).

## Installation

Pick the channel that matches your Hyprland version — only the last argument changes:

```bash
# Hyprland >= 0.55  (.lua)
curl -fsSL https://raw.githubusercontent.com/SzymCode/hyprland-config/main/install.sh | bash -s -- lua

# Hyprland < 0.55   (.conf)
curl -fsSL https://raw.githubusercontent.com/SzymCode/hyprland-config/main/install.sh | bash -s -- conf
```

Pin a version:

```bash
curl -fsSL https://raw.githubusercontent.com/SzymCode/hyprland-config/main/install.sh | bash -s -- lua 1.0.0
curl -fsSL https://raw.githubusercontent.com/SzymCode/hyprland-config/main/install.sh | bash -s -- conf 1.0.0
```

Or run a local checkout:

```bash
./install.sh lua
./install.sh conf
```

## Structure

- `.config/hypr/` – Hyprland configuration (`.lua` on this channel)
- `.config/fish/` – Grind helpers (open IDE windows across workspaces)
- `scripts/` – Shared shell utilities

## Features

- Workspace layouts, keybindings, window rules, monitors, animations
- Blur-aware decorations + layer rules (waybar) and no-blur rules for browsers/office
- Grind scripts to open Cursor / Antigravity across workspaces 3–10
- `install.sh lua|conf` pulls the matching GitHub release into `$HOME`
