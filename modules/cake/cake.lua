local mainMod = "SUPER"

-- It's okay to not use UWSM because these just talk to the cake daemon over
-- D-Bus and are not long-lived.
hl.bind(mainMod .. " + D", hl.dsp.exec_cmd(cake .. " popup toggle run"))

-- Logout menu
hl.bind(mainMod .. " + Escape", hl.dsp.exec_cmd(cake .. " popup toggle power"))
hl.bind(
    "XF86PowerOff",
    hl.dsp.exec_cmd(cake .. " popup toggle power"),
    { locked = true }
)

hl.layer_rule({ match = { namespace = "cake-scrim" }, blur = true, order = 1 })
