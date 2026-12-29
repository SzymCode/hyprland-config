-------------------------------------------------------
-- Monitor Setup
-- name: "eDP-1 1920x1080@144"
-- Pins the laptop panel so a reload or a second display cannot drop it to 60 Hz.
-------------------------------------------------------

hl.monitor({
    output = "eDP-1",
    mode = "1920x1080@144",
    position = "auto",
    scale = 1,
})

hl.monitor({
    output = "",
    mode = "preferred",
    position = "auto",
    scale = 1,
})
