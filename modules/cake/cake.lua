local mainMod = "SUPER"

-- It's okay to not use UWSM because these are just quickly interacting
-- with the ags daemon and not long-lived
hl.bind(mainMod .. " + D", hl.dsp.exec_cmd(ags .. " toggle run"))

-- Logout menu
hl.bind(mainMod .. " + Escape", hl.dsp.exec_cmd(ags .. " toggle power"))
hl.bind(
    "XF86PowerOff",
    hl.dsp.exec_cmd(ags .. " toggle power"),
    { locked = true }
)

hl.layer_rule({ match = { namespace = "cake-scrim" }, blur = true, order = 1 })
