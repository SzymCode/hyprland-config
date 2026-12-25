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

The installer backs up overwritten files to `~/.local/share/hyprland-config/backups/`, copies only config paths, keeps an existing `grind_projects.fish` and variant selectors (`animation.lua`, `decoration.lua`, `monitor.lua`, …), and appends the grind source to `config.fish` when needed.

## Keybindings

| Bind | Action |
|------|--------|
| `SUPER + S` | flameshot |
| `SUPER + V` | cliphist |
| `SUPER + SHIFT + V` | toggle floating |
| `ALT + Tab` | cycle windows |
| `SUPER + ALT + C` / `A` | grind Cursor / Antigravity |
| `SUPER + ALT + SHIFT + C` / `A` | close grind windows |
| Super + \` | open grind panel |
| `SUPER + SHIFT + D` | show `hyprctl configerrors` |

## Structure

- `.config/hypr/` – Hyprland Lua configuration
- `.config/fish/` – Grind helpers
- `scripts/` – Shared shell utilities

## Features

- Workspace layouts, keybindings, window rules, monitors, animations
- Blur-aware decorations, waybar layer rules, no-blur rules for browsers/office
- Battery-aware blur (off on battery, on when AC is online)
- Lua grind + workspace swap (`grind` detects already open IDE projects and shows the waybar widget; `grind-c` / `grind-a` still launch them)
- `install.sh auto|lua|conf` pulls the matching GitHub release
