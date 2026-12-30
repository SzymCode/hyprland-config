#!/usr/bin/env bash
# Clipboard history with image previews.
# Enter copies, Alt+D deletes the selected entry, Alt+X clears everything.
set -euo pipefail

THUMBS="${XDG_CACHE_HOME:-$HOME/.cache}/hyprland-config/clipboard"
THEME="$HOME/.config/rofi/config-cliphist.rasi"
mkdir -p "$THUMBS"
chmod 700 "$THUMBS"

args=(-dmenu -i -replace -show-icons -display-columns 2 -format s
    -kb-custom-1 "Alt+d" -kb-custom-2 "Alt+x"
    -mesg "Enter: copy   Alt+D: delete   Alt+X: clear all")
if [ -f "$THEME" ]; then
    args+=(-config "$THEME")
fi
args+=(-theme-str 'listbox { children: [ "inputbar", "message", "listview" ]; }
    message { padding: 0.5em 1.5em; background-color: transparent; }
    textbox { background-color: transparent; text-color: #ffffffcc; }
    element { padding: 0.5em 1em; spacing: 1em; }
    element-icon { size: 5em; border-radius: 0.3em; }')

rows() {
    local list ids
    list="$(cliphist list | tr -d '\0')"
    ids="$(awk -F '\t' '$2 ~ /^\[\[ binary data .* (png|jpg|jpeg|gif|bmp|webp) / { print $1 }' <<<"$list")"
    # Decode only images that are not cached yet and drop the ones that left the history.
    comm -13 <(find "$THUMBS" -type f -printf '%f\n' | sort) <(sort <<<"$ids") | sed '/^$/d' |
        xargs -r -P 8 -I{} sh -c 'umask 077; printf "%s\t" "$1" | cliphist decode > "$2/$1.part" && mv "$2/$1.part" "$2/$1"' _ {} "$THUMBS"
    comm -23 <(find "$THUMBS" -type f -printf '%f\n' | sort) <(sort <<<"$ids") |
        while read -r old; do rm -f "$THUMBS/$old"; done
    awk -F '\t' -v dir="$THUMBS" '
        $2 ~ /^\[\[ binary data .* (png|jpg|jpeg|gif|bmp|webp) / { printf "%s%cicon%c%s/%s\n", $0, 0, 31, dir, $1; next }
        { print }' <<<"$list"
}

row=0
while true; do
    code=0
    picked="$(rows | rofi "${args[@]}" -selected-row "$row")" || code=$?
    case "$code" in
        0)
            [ -n "$picked" ] || exit 0
            printf '%s' "$picked" | cliphist decode | wl-copy
            exit 0
            ;;
        10)
            row="$(cliphist list | cut -f1 | grep -nx -- "${picked%%$'\t'*}" | cut -d: -f1 || echo 1)"
            row=$((row - 1))
            printf '%s' "$picked" | cliphist delete
            ;;
        11)
            answer="$(printf 'No\nYes\n' | rofi "${args[@]}" -display-columns 1 -mesg "Clear the whole clipboard history?")" || exit 0
            if [ "$answer" = Yes ]; then
                cliphist wipe
                find "$THUMBS" -type f -delete
                notify-send -a Clipboard "Clipboard" "History cleared"
            fi
            exit 0
            ;;
        *) exit 0 ;;
    esac
done
