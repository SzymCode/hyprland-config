-- -----------------------------------------------------
-- Input
-- -----------------------------------------------------

hl.config({
    input = {
        kb_layout = "us,pl",
        kb_variant = "",
        kb_model = "",
        kb_options = "grp:win_space_toggle",
        kb_rules = "",
        numlock_by_default = true,
        follow_mouse = 1,
        mouse_refocus = false,
        sensitivity = 0,
        touchpad = {
            natural_scroll = false,
            scroll_factor = 1.0,
            disable_while_typing = false,
        },
    },
})

hl.device({
    name = "etps/2-elantech-touchpad",
    accel_profile = "custom 1.0 0.0 1.3",
})

hl.device({
    name = "pnp0c50:00-04f3:30aa-touchpad",
    accel_profile = "custom 1.0 0.0 1.3",
})
