-- Applied after ML4W window variants, which otherwise restore larger gaps.

hl.config({
    general = {
        gaps_in = 2,
        gaps_out = 3,
    },
    -- If anything turns DPMS off, a key or the mouse brings the panel back.
    misc = {
        key_press_enables_dpms = true,
        mouse_move_enables_dpms = true,
    },
})
