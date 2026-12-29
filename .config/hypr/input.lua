-- -----------------------------------------------------
-- Input
-- Shared defaults. Per-device touchpad names live in
-- ~/.config/hypr/input-devices.lua on each machine.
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
            disable_while_typing = true,
        },
    },
})
