#!/usr/bin/env bash
# Encrypted daily backup of projects, settings and secrets with restic.
#
#   backup.sh setup <repository>   create the password and the repository, then enable the daily timer
#   backup.sh run                  back up now
#   backup.sh restic <args>        run restic on the repository, e.g. "snapshots" or
#                                  "restore latest --target ~/restored --include ~/.ssh"
set -euo pipefail

CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/hyprland-config"
ENV_FILE="$CONFIG_DIR/backup.env"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/hyprland-config"
STAMP="$STATE_DIR/backup-ok"
WARN_AFTER_DAYS=3

excludes() {
    cat <<EOF
node_modules
.pnpm-store
.nuxt
.output
.next
.turbo
.venv
.wrangler/tmp
__pycache__
_build
dist
Cache
Cache_Data
CachedData
CachedExtensionVSIXs
Code Cache
GPUCache
DawnGraphiteCache
DawnWebGPUCache
Crashpad
Service Worker
$HOME/.config/*/logs
$HOME/.config/*/snapshots
$HOME/.config/*/Partitions
$HOME/.config/*/WebStorage
$HOME/.config/*/User/globalStorage
$HOME/.config/*/User/workspaceStorage
$HOME/.config/mozilla/firefox/*/storage
$HOME/.config/discord
$HOME/.config/google-chrome*
$HOME/.config/chromium*
$HOME/.config/elephant
$HOME/.cursor/extensions
$HOME/.cursor/projects/*/terminals
EOF
}

load() {
    if [ ! -r "$ENV_FILE" ]; then
        echo "Not configured. Run: $0 setup <repository>" >&2
        exit 1
    fi
    set -a
    # shellcheck disable=SC1090
    . "$ENV_FILE"
    set +a
}

fail() {
    # One missed day is normal on a laptop, so only a longer gap is worth a notification.
    if [ -z "$(find "$STAMP" -mtime "-$WARN_AFTER_DAYS" 2>/dev/null)" ]; then
        notify-send -u critical -a Backup -i dialog-warning "Backup failed" \
            "No successful backup for $WARN_AFTER_DAYS days. See: journalctl --user -u home-backup" || true
    fi
}

run() {
    load
    trap fail ERR
    mkdir -p "$STATE_DIR"
    if command -v pacman >/dev/null; then
        pacman -Qqen > "$STATE_DIR/packages-native.txt" || true
        pacman -Qqem > "$STATE_DIR/packages-foreign.txt" || true
    fi
    local paths=() path
    for path in projects Documents Desktop Pictures .ssh .gnupg .gitconfig .npmrc .config .cursor .mydotfiles \
        .local/bin .local/share/keyrings .local/share/fish .local/share/applications \
        .local/state/desk .local/state/deskbot .local/state/hyprland-config; do
        [ -e "$HOME/$path" ] && paths+=("$HOME/$path")
    done
    # BACKUP_EXTRA in backup.env: more paths, separated with ":".
    while IFS= read -r -d : path; do
        [ -n "$path" ] && [ -e "$path" ] && paths+=("$path")
    done <<< "${BACKUP_EXTRA:-}:"

    restic unlock -q
    local code=0
    restic backup --exclude-caches --exclude-file <(excludes) --tag auto "${paths[@]}" || code=$?
    # 3 means that some files changed or disappeared while they were being read.
    [ "$code" -eq 0 ] || [ "$code" -eq 3 ] || { fail; exit "$code"; }
    restic forget -q --tag auto --keep-daily 7 --keep-weekly 4 --keep-monthly 6 --prune
    if [ "$(date +%u)" = 7 ]; then
        restic check -q --read-data-subset=2%
    fi
    touch "$STAMP"
}

setup() {
    local repository="${1:?Usage: $0 setup <repository>}" password="$CONFIG_DIR/backup-password"
    mkdir -p "$CONFIG_DIR"
    chmod 700 "$CONFIG_DIR"
    if [ ! -s "$password" ]; then
        (umask 077 && head -c 32 /dev/urandom | base64 | tr -d '\n' > "$password")
    fi
    if [ ! -e "$ENV_FILE" ]; then
        (umask 077 && printf 'RESTIC_REPOSITORY=%q\nRESTIC_PASSWORD_FILE=%q\nBACKUP_EXTRA=\n' "$repository" "$password" > "$ENV_FILE")
    fi
    load
    restic cat config >/dev/null 2>&1 || restic init
    systemctl --user daemon-reload
    systemctl --user enable --now home-backup.timer
    echo "Save the password from $password somewhere else. Without it the backup cannot be opened."
}

case "${1:-}" in
    setup) shift; setup "$@" ;;
    run) run ;;
    restic) shift; load; exec restic "$@" ;;
    *) sed -n '2,8s/^# \{0,1\}//p' "$0"; exit 2 ;;
esac
