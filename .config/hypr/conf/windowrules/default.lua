-- -----------------------------------------------------
-- Window rules
-- Ported from windowrules/default.conf
-- -----------------------------------------------------

-- Browsers - no compositor blur (sharper text, less GPU)
hl.window_rule({
    name = "no-blur-browsers",
    match = {
        class = "(firefox|chromium|Chromium|google-chrome|Google-chrome|brave-browser|Brave-browser|microsoft-edge|Microsoft-edge|vivaldi-stable|Vivaldi-stable|opera|Opera)",
    },
    no_blur = true,
    opaque = true,
})

-- FreeOffice (SoftMaker: tm/pm/pr) + common office suites
hl.window_rule({
    name = "no-blur-office",
    match = {
        class = "^(tm|pm|pr|TextMaker|PlanMaker|Presentations|freeoffice.*|libreoffice.*|soffice|DesktopEditors|onlyoffice.*|wps|wpsoffice)$",
    },
    no_blur = true,
    opaque = true,
})

hl.window_rule({
    name = "ide-glass",
    match = { class = "^(cursor|antigravity-ide)$" },
    opacity = 0.95,
})

hl.window_rule({
    name = "network-manager",
    match = { class = "com.network.manager" },
    float = true,
    center = true,
    size = "600 450",
})

hl.window_rule({
    name = "grind-panel",
    match = { class = "^(grind-panel|com.szymcode.grind-panel)$" },
    float = true,
    center = true,
    size = "640 420",
    no_anim = true,
})

hl.window_rule({
    name = "helper-chat",
    match = { class = "^(discord|vesktop|webcord|discord-canary|org.telegram.desktop|TelegramDesktop|signal|Signal)$" },
    float = true,
    center = true,
    size = "1100 760",
})

hl.window_rule({
    name = "picture-in-picture",
    match = { title = [[^([Pp]icture[-\s]?[Ii]n[-\s]?[Pp]icture)(.*)$]] },
    float = true,
    pin = true,
    center = true,
})

hl.window_rule({
    name = "desktop-portal",
    match = { class = "^(xdg-desktop-portal-gtk|xdg-desktop-portal-hyprland|org.freedesktop.impl.portal.desktop.gtk)$" },
    float = true,
    center = true,
})

hl.window_rule({
    name = "scratch-terminal",
    match = { class = "^desk-scratch$" },
    workspace = "special:scratch",
    float = true,
    center = true,
    size = "1200 720",
})
