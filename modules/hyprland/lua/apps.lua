local M = {}

M.uwsm = paths.uwsm
M.grimblast = paths.grimblast
M.hyprpicker = paths.hyprpicker
M.playerctl = paths.playerctl
M.brightnessctl = paths.brightnessctl
M.wpctl = paths.wpctl

M.launch = M.uwsm .. " --"
M.terminal = M.uwsm .. " -T --"

M.browser = M.launch .. " firefox.desktop"
M.secondary_browser = M.launch .. " chromium-browser.desktop"
M.file_explorer = M.terminal .. " yazi.desktop"
M.editor = M.terminal .. " nvim.desktop"
M.discord = M.launch .. " discord.desktop"

M.grimblast_copy = M.grimblast .. " copy"
M.grimblast_copy_area = M.grimblast .. " copy area"
M.hyprpicker_cmd = M.hyprpicker .. " -a"
M.playerctl_next = M.playerctl .. " next"
M.playerctl_previous = M.playerctl .. " previous"
M.playerctl_play_pause = M.playerctl .. " play-pause"
M.brightnessctl_down = M.brightnessctl .. " set 10%-"
M.brightnessctl_up = M.brightnessctl .. " set 10%+"
M.wpctl_mute = M.wpctl .. " set-mute @DEFAULT_SINK@ toggle"
M.wpctl_vol_down = M.wpctl .. " set-volume @DEFAULT_SINK@ 5%-"
M.wpctl_vol_up = M.wpctl .. " set-volume @DEFAULT_SINK@ 5%+"

return M
