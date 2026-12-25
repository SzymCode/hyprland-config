# ==========================================
# GRIND CONFIG — HYPRLAND + FISH
# ==========================================

source ~/.config/fish/grind_projects.fish

function grind
    if test (count $argv) -eq 0
        if not command -q hyprctl
            echo "ERROR: hyprctl not found"
            return 1
        end

        hyprctl eval "grind_detect()"
        if test -s ~/.cache/hyprland-config/grind-map.txt
            echo "Detected open projects:"
            cat ~/.cache/hyprland-config/grind-map.txt
        else
            echo "No open IDE projects found"
        end
        return
    end

    set -l executable $argv[1]
    set -l class $argv[2]

    if test (count $argv) -lt 2
        echo "Usage: grind                  detect open projects and show the widget"
        echo "       grind <executable> <class>"
        echo "  grind-c    open Cursor projects"
        echo "  grind-a    open Antigravity projects"
        return 1
    end

    if not command -q $executable
        echo "ERROR: command not found: $executable"
        return 1
    end

    if not command -q hyprctl
        echo "ERROR: hyprctl not found"
        return 1
    end

    set -l project_count (count $GRIND_PROJECTS)
    if test $project_count -eq 0
        echo "ERROR: GRIND_PROJECTS is empty!"
        return 1
    end

    hyprctl eval "grind_open('$executable', '$class')"
end

function grind_close
    set -l cls $argv[1]
    hyprctl eval "grind_close('$cls')"
end

function grind-c
    grind cursor cursor
end

function grind-cx
    grind_close cursor
end

function grind-a
    grind antigravity-ide antigravity-ide
end

function grind-ax
    grind_close antigravity-ide
end
