#!/usr/bin/env bash
# Warn before memory runs out. Started once from hyprland.lua.
set -uo pipefail

exec 9> "${XDG_RUNTIME_DIR:-/tmp}/hypr-ram-watch.lock"
flock -n 9 || exit 0

# Prints ok, low or between, then the free memory in GB.
level() {
    awk '
        { v[$1] = $2 }
        END {
            free = 100 * v["MemAvailable:"] / v["MemTotal:"]
            swap = v["SwapTotal:"] ? 100 * v["SwapFree:"] / v["SwapTotal:"] : 0
            state = "between"
            if (free < 10 || (free < 15 && swap < 10)) state = "low"
            else if (free > 20) state = "ok"
            printf "%s %.1f\n", state, v["MemAvailable:"] / 1048576
        }' "${MEMINFO:-/proc/meminfo}"
}

biggest() {
    # desk knows which project uses the memory; ps only knows program names.
    if command -v desk >/dev/null && command -v jq >/dev/null; then
        timeout 40 desk memory 2>/dev/null 9>&- \
            | jq -r '.data | [(.projects[] | {n: .project, mb}), (.apps[] | {n: .name, mb})] | sort_by(-.mb)[:4][] | "\(.n): \(.mb / 1024 * 10 | round / 10) GB"' 2>/dev/null \
            && return
    fi
    ps -eo rss=,comm= | awk '{ rss = $1; $1 = ""; sum[$0] += rss } END { for (n in sum) printf "%d%s\n", sum[n], n }' \
        | sort -rn | awk 'NR <= 4 { mb = $1 / 1024; $1 = ""; printf "%s: %.1f GB\n", substr($0, 2), mb / 1024 }'
}

if [ "${1:-}" = check ]; then
    level
    biggest
    exit 0
fi

low=0
warned=0
while :; do
    read -r state free < <(level)
    case "$state" in
        low) low=$((low + 1)) ;;
        ok) low=0; warned=0 ;;
        *) low=0 ;;
    esac
    # Two checks in a row, so a short build does not warn. Warn again only after memory recovers.
    if [ "$low" -ge 2 ] && [ "$warned" -eq 0 ]; then
        warned=1
        notify-send -u critical -a Memory -i dialog-warning "Memory is running out: $free GB free" "$(biggest)" 9>&-
    fi
    sleep "${RAM_WATCH_INTERVAL:-20}" 9>&-
done
