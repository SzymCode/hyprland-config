-- -----------------------------------------------------
-- General window decoration
-- name: "Rounding All Blur"
-- Ported from rounding-all-blur.conf
-- -----------------------------------------------------

hl.config({
    decoration = {
        rounding = 4,
        active_opacity = 0.9,
        inactive_opacity = 0.5,
        fullscreen_opacity = 0.9,

        blur = {
            enabled = true,
            size = 3,
            passes = 4,
            new_optimizations = true,
            ignore_opacity = true,
            xray = false,
        },
    },
})

hl.layer_rule({
    match = { namespace = "waybar" },
    blur = true,
    ignore_alpha = 0,
})
