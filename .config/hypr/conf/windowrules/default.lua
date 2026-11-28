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
    name = "cursor-glass",
    match = { class = "^(cursor)$" },
    opacity = 0.85,
})

hl.window_rule({
    name = "network-manager",
    match = { class = "com.network.manager" },
    float = true,
    center = true,
    size = "600 450",
})
