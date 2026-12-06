-- Firefox Picture-in-Picture: floating, pinned, 25% of the screen width (16:9), top-right corner.
-- Firefox sets the PiP title after the window opens, so a window rule alone can miss it and the video gets tiled.
-- That is why the same thing is also done from the window.open / window.title events.
-- The title must be exactly "Picture-in-Picture": a page whose title merely contains those words is not a PiP window.
local TITLE = "^Picture[- ]in[- ][Pp]icture$"

pcall(hl.window_rule, {
    name  = "rice-pip-float",
    match = { title = "^Picture(-| )in(-| )[Pp]icture$" },
    float = true,
    pin   = true,
})

local function place(win)
    if not win or not win.title or not string.find(win.title, TITLE) then return end
    pcall(function()
        hl.dispatch(hl.dsp.window.float({ action = "on", window = win }))
        hl.dispatch(hl.dsp.window.pin({ action = "on", window = win }))
        local mon = hl.get_active_monitor()
        if not (mon and mon.width and mon.height) then return end
        local scale = mon.scale or 1
        local mw, mh = mon.width / scale, mon.height / scale
        local w = math.floor(mw * 0.25)
        local h = math.floor(w * 9 / 16)
        local gap = math.min(mw, mh) * 0.03
        hl.dispatch(hl.dsp.window.resize({ x = w, y = h, window = win }))
        hl.dispatch(hl.dsp.window.move({ x = math.floor(mon.x + mw - w - gap), y = math.floor(mon.y + gap),
            relative = false, window = win }))
        hl.dispatch(hl.dsp.window.set_prop({ prop = "keep_aspect_ratio", value = "true", window = win }))
    end)
end

hl.on("window.open", place)
hl.on("window.title", place)
