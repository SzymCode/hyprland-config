
# ==========================================
# GRIND CONFIG — HYPRLAND + FISH
# ==========================================

source ~/.config/fish/grind_projects.fish

# Wspólna funkcja uruchamiająca IDE
function grind
    set -l current_ws (hyprctl activeworkspace -j | jq -r '.id')
    set -l executable $argv[1]
    set -l class (string lower $argv[2])

    set -l project_count (count $GRIND_PROJECTS)

    if test $project_count -eq 0
        echo "BŁĄD: GRIND_PROJECTS jest puste!"
        return 1
    end

    for ws in (seq 3 10)
        # Indeksowanie od 1, bez indeksu 0
        set -l index (math "((($ws - 3) % $project_count) + 1)")
        set -l project $GRIND_PROJECTS[$index]

        if not test -d "$project"
            echo "BŁĄD: Projekt nie istnieje: $project"
            continue
        end

        echo "Workspace $ws -> $project"

        hyprctl dispatch workspace $ws
        $executable --new-window "$project" >/dev/null 2>&1 &

        set -l attempts 0

        while not hyprctl clients -j | jq -e \
            --argjson ws $ws \
            --arg cls $class \
            '.[] | select(
                .workspace.id == $ws and
                (.class | ascii_downcase) == $cls
            )' >/dev/null 2>&1

            sleep 0.1
            set attempts (math "$attempts + 1")

            if test $attempts -ge 150
                echo "Timeout: workspace $ws ($class)"
                break
            end
        end
    end

    hyprctl dispatch workspace $current_ws
end


# Zamknij wszystkie okna aplikacji
function grind_close
    set -l cls (string lower $argv[1])

    for address in (hyprctl clients -j | jq -r \
        --arg cls $cls \
        '.[] | select((.class | ascii_downcase) == $cls) | .address')
        hyprctl dispatch closewindow address:$address
    end
end


# CURSOR
function grind-c
    grind cursor cursor
end

function grind-cx
    grind_close cursor
end


# ANTIGRAVITY IDE
function grind-a
    grind antigravity-ide antigravity-ide
end

function grind-ax
    grind_close antigravity-ide
end
