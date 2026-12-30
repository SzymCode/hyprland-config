#!/usr/bin/env bash
set -euo pipefail

REPO_URL="https://github.com/SzymCode/hyprland-config.git"
TMP_DIR="${HOME}/temp-hyprland-config"
BACKUP_ROOT="${HOME}/.local/share/hyprland-config/backups"
CHANNEL=""
VERSION=""
ASSUME_YES=0
DRY_RUN=0

RED="\033[0;31m"
GREEN="\033[0;32m"
YELLOW="\033[0;33m"
CYAN="\033[0;36m"
RESET="\033[0m"

usage() {
    cat <<EOF
Usage: $0 <auto|lua|conf> [version] [--yes] [--dry-run]

  $0 auto           # pick lua/conf from hyprctl version
  $0 lua            # latest lua release  (Hyprland >= 0.55)
  $0 conf           # latest conf release (Hyprland < 0.55)
  $0 lua 1.0.0      # pin lua/v1.0.0
  $0 conf 1.0.0     # pin conf/v1.0.0

Flags:
  --yes, -y         skip confirmation
  --dry-run         print actions, copy nothing
EOF
    exit 1
}

log() { echo -e "${CYAN}$*${RESET}"; }
ok() { echo -e "${GREEN}$*${RESET}"; }
warn() { echo -e "${YELLOW}$*${RESET}"; }
err() { echo -e "${RED}$*${RESET}"; }

while [ $# -gt 0 ]; do
    case "$1" in
        auto|lua|conf)
            CHANNEL="$1"
            ;;
        --yes|-y)
            ASSUME_YES=1
            ;;
        --dry-run)
            DRY_RUN=1
            ;;
        -h|--help)
            usage
            ;;
        *)
            if [ -z "$VERSION" ] && [[ "$1" =~ ^v?[0-9] ]]; then
                VERSION="$1"
            else
                err "Unknown argument: $1"
                usage
            fi
            ;;
    esac
    shift
done

if [ -z "$CHANNEL" ]; then
    usage
fi

detect_channel() {
    local raw version major minor
    raw="$(hyprctl version 2>/dev/null | head -n 1 || true)"
    version="$(printf '%s\n' "$raw" | grep -oE '[0-9]+\.[0-9]+(\.[0-9]+)?' | head -n 1 || true)"
    if [ -z "$version" ]; then
        err "Could not read Hyprland version. Pass lua or conf explicitly."
        exit 1
    fi
    major="${version%%.*}"
    minor="${version#*.}"
    minor="${minor%%.*}"
    if [ "$major" -gt 0 ] || { [ "$major" -eq 0 ] && [ "$minor" -ge 55 ]; }; then
        echo lua
    else
        echo conf
    fi
}

if [ "$CHANNEL" = "auto" ]; then
    CHANNEL="$(detect_channel)"
    log "Detected channel: ${CHANNEL}"
fi

resolve_tag() {
    if [ -n "$VERSION" ]; then
        VERSION="${VERSION#v}"
        echo "${CHANNEL}/v${VERSION}"
        return
    fi

    git ls-remote --tags --refs "$REPO_URL" \
        | awk '{print $2}' \
        | sed 's|refs/tags/||' \
        | grep "^${CHANNEL}/v" \
        | sort -V \
        | tail -n 1
}

TAG="$(resolve_tag)"

if [ -z "$TAG" ]; then
    err "No release found for channel '${CHANNEL}'."
    warn "Check https://github.com/SzymCode/hyprland-config/releases"
    exit 1
fi

echo
log "Channel:  ${CHANNEL}"
log "Release:  ${TAG}"
log "Target:   ${HOME}"
echo
log "This will install config files into ~/.config and ~/scripts."
log "Existing files are backed up first. Machine files are kept if they already exist:"
log "  grind_projects.fish, input-devices.lua, monitor.lua, and other variant selectors."

if [ "$DRY_RUN" -eq 0 ] && [ "$ASSUME_YES" -eq 0 ]; then
    if [ ! -r /dev/tty ]; then
        err "No terminal available for confirmation. Re-run with --yes."
        exit 1
    fi
    printf "%b" "${YELLOW}Continue? [y/N]: ${RESET}" >/dev/tty
    # curl | bash leaves stdin attached to the script pipe, so read the answer from the terminal.
    read -r CONFIRM </dev/tty
    CONFIRM=${CONFIRM:-N}
    echo >/dev/tty
    if [ "$CONFIRM" != "y" ] && [ "$CONFIRM" != "Y" ]; then
        err "Aborted."
        exit 1
    fi
fi

run() {
    if [ "$DRY_RUN" -eq 1 ]; then
        echo "DRY-RUN: $*"
    else
        "$@"
    fi
}

log "Cloning ${TAG}..."
rm -rf "$TMP_DIR"
git clone --depth 1 --branch "$TAG" "$REPO_URL" "$TMP_DIR"

if [ -f "$TMP_DIR/scripts/variables/colors.sh" ]; then
    # shellcheck disable=SC1091
    . "$TMP_DIR/scripts/variables/colors.sh"
fi

if [ -f "$TMP_DIR/packages.txt" ]; then
    log "Runtime packages for overlay binds: $(tr '\n' ' ' < "$TMP_DIR/packages.txt")"
fi

STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP_DIR="${BACKUP_ROOT}/${STAMP}"
run mkdir -p "$BACKUP_DIR"

backup_if_exists() {
    local src="$1"
    if [ -e "$src" ]; then
        local dest="${BACKUP_DIR}${src#$HOME}"
        run mkdir -p "$(dirname "$dest")"
        run cp -a "$src" "$dest"
    fi
}

should_preserve() {
    local rel="$1"
    local dest="${HOME}/${rel}"
    [ -f "$dest" ] || return 1
    case "$rel" in
        .config/fish/grind_projects.fish|\
        .config/hypr/input-devices.lua|\
        .config/hypr/conf/animation.lua|\
        .config/hypr/conf/decoration.lua|\
        .config/hypr/conf/monitor.lua|\
        .config/hypr/conf/layout.lua|\
        .config/hypr/conf/keybinding.lua|\
        .config/hypr/conf/windowrule.lua|\
        .config/hypr/conf/environment.lua|\
        .config/hypr/conf/window.lua|\
        .config/hypr/conf/workspace.lua|\
        .config/hypr/custom.lua)
            return 0
            ;;
    esac
    return 1
}

install_file() {
    local rel="$1"
    local src="${TMP_DIR}/${rel}"
    local dest="${HOME}/${rel}"
    [ -f "$src" ] || return 0
    if should_preserve "$rel"; then
        warn "Keeping existing ~/${rel}"
        backup_if_exists "$dest"
        return 0
    fi
    backup_if_exists "$dest"
    run mkdir -p "$(dirname "$dest")"
    run cp -a "$src" "$dest"
}

install_tree() {
    local rel="$1"
    local src="${TMP_DIR}/${rel}"
    [ -d "$src" ] || return 0
    while IFS= read -r -d '' file; do
        local file_rel="${file#${TMP_DIR}/}"
        install_file "$file_rel"
    done < <(find "$src" -type f -print0)
}

log "Backing up and installing..."
install_tree ".config/hypr"
install_file "scripts/variables/colors.sh"
install_file ".config/fish/grind.fish"
install_file ".config/waybar/grind-module.json"
install_file ".config/waybar/desk-module.json"
install_file ".config/waybar/recording-module.json"
if [ "$CHANNEL" = "lua" ]; then
    install_file ".config/waybar/workspace-click.sh"
    install_file ".config/waybar/workspaces-lua.json"
    if [ "$DRY_RUN" -eq 0 ] && [ -f "${HOME}/.config/waybar/workspace-click.sh" ]; then
        chmod +x "${HOME}/.config/waybar/workspace-click.sh"
    fi
fi

# ML4W starts the swaync binary while D-Bus activates swaync.service, so two copies fight.
AUTOSTART="${HOME}/.config/hypr/conf/autostart.lua"
if [ "$CHANNEL" = "lua" ] && grep -Eq '^[[:space:]]*hl\.exec_cmd\("swaync"\)' "$AUTOSTART" 2>/dev/null; then
    backup_if_exists "$AUTOSTART"
    if [ "$DRY_RUN" -eq 1 ]; then
        echo "DRY-RUN: start swaync through swaync.service in ${AUTOSTART}"
    else
        sed -i -E 's/^([[:space:]]*)hl\.exec_cmd\("swaync"\)/\1hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP \&\& systemctl --user start swaync.service")/' "$AUTOSTART"
    fi
fi

# Only for machines with the Astrill VPN client.
if [ "$CHANNEL" = "lua" ] && [ -x "/opt/astrill/astrill" ]; then
    install_file ".config/systemd/user/astrill-resume.service"
    run systemctl --user daemon-reload || warn "systemctl --user daemon-reload failed"
    run systemctl --user enable --now astrill-resume.service || warn "Could not enable astrill-resume.service"
    if systemctl -q is-enabled astrill-reconnect.service 2>/dev/null; then
        warn "The packaged Astrill unit cannot open the display. Disable it: sudo systemctl disable astrill-reconnect.service"
    fi
fi

# Astrill preloads a library that makes file(1) crash on every run.
if [ -s /etc/ld.so.preload ] && grep -q liblsp /etc/ld.so.preload; then
    install_file ".local/bin/file"
    install_file ".local/bin/xdg-mime"
fi

# The timer stays off until "backup.sh setup" creates the repository.
if [ "$CHANNEL" = "lua" ]; then
    install_file ".config/systemd/user/home-backup.service"
    install_file ".config/systemd/user/home-backup.timer"
    run systemctl --user daemon-reload || warn "systemctl --user daemon-reload failed"
fi

# Hyprland Lua cannot use Waybar's legacy hyprland/workspaces activate path.
if [ "$CHANNEL" = "lua" ] && [ -d "${HOME}/.config/waybar/themes" ]; then
    WS_INCLUDE='~/.config/waybar/workspaces-lua.json'
    while IFS= read -r -d '' theme; do
        if ! grep -q 'hyprland/workspaces\|ext/workspaces\|modules.json' "$theme"; then
            continue
        fi
        backup_if_exists "$theme"
        if [ "$DRY_RUN" -eq 1 ]; then
            echo "DRY-RUN: switch ${theme} to ext/workspaces"
            continue
        fi
        python3 - "$theme" "$WS_INCLUDE" <<'PY'
import pathlib, sys
path = pathlib.Path(sys.argv[1])
include = sys.argv[2]
text = path.read_text()
if include not in text:
    needle = '"~/.config/waybar/modules.json"'
    if needle in text:
        text = text.replace(needle, needle + ',\n        "' + include + '"', 1)
    elif '"include"' in text:
        text = text.replace('"include": [', '"include": [\n        "' + include + '",', 1)
text = text.replace('"hyprland/workspaces"', '"ext/workspaces"')
path.write_text(text)
PY
    done < <(find "${HOME}/.config/waybar/themes" -type f -name config -print0)
fi

# Put the desk and recording modules on Waybar themes that already show grind.
if [ -d "${HOME}/.config/waybar/themes" ]; then
    while IFS= read -r -d '' theme; do
        if ! grep -q 'custom/grind' "$theme"; then
            continue
        fi
        backup_if_exists "$theme"
        if [ "$DRY_RUN" -eq 1 ]; then
            echo "DRY-RUN: wire custom/desk and custom/recording into ${theme}"
            continue
        fi
        python3 - "$theme" <<'PY'
import pathlib, sys
path = pathlib.Path(sys.argv[1])
text = path.read_text()
for name, after in (("desk", "grind"), ("recording", "desk")):
    include = f"~/.config/waybar/{name}-module.json"
    if include not in text:
        needle = '"~/.config/waybar/modules.json"'
        if needle in text:
            text = text.replace(needle, needle + ',\n        "' + include + '"', 1)
        elif '"include"' in text:
            text = text.replace('"include": [', '"include": [\n        "' + include + '",', 1)
    if f'"custom/{name}"' not in text:
        text = text.replace(f'"custom/{after}"', f'"custom/{after}",\n        "custom/{name}"', 1)
path.write_text(text)
PY
    done < <(find "${HOME}/.config/waybar/themes" -type f -name config -print0)
fi

# Keep a personal project list if the user already has one.
if [ -f "${HOME}/.config/fish/grind_projects.fish" ]; then
    warn "Keeping existing ~/.config/fish/grind_projects.fish"
    backup_if_exists "${HOME}/.config/fish/grind_projects.fish"
else
    install_file ".config/fish/grind_projects.fish"
fi

# Do not wipe a fuller fish config: append the grind source when needed.
FISH_CONFIG="${HOME}/.config/fish/config.fish"
GRIND_SOURCE='source ~/.config/fish/grind.fish'
if [ -f "$FISH_CONFIG" ]; then
    backup_if_exists "$FISH_CONFIG"
    if ! grep -Fqx "$GRIND_SOURCE" "$FISH_CONFIG"; then
        if [ "$DRY_RUN" -eq 1 ]; then
            echo "DRY-RUN: append grind source to ${FISH_CONFIG}"
        else
            printf '\n%s\n' "$GRIND_SOURCE" >> "$FISH_CONFIG"
        fi
    fi
else
    install_file ".config/fish/config.fish"
fi

rm -rf "$TMP_DIR"

echo
ok "Installed ${TAG} successfully."
ok "Backup: ${BACKUP_DIR}"
