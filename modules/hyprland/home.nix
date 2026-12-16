{ lib, pkgs, ... }:
{
  wayland.windowManager.hyprland = {
    enable = true;
    configType = "lua";

    # Not needed because of UWSM
    systemd.enable = false;

    plugins = with pkgs.hyprlandPlugins; [
      shadows-plus-plus
    ];

    extraLuaFiles = {
      "00-options" = ./lua/options.lua;
      "01-animations" = ./lua/animations.lua;
      # Hosts can override entries with a definition between these two,
      # e.g. lib.mkOrder 1500 "M.browser = ..."
      "02-apps".content = lib.mkMerge [
        (
          "local paths = ${
            lib.generators.toLua { } {
              uwsm = lib.getExe' pkgs.uwsm "uwsm-app";
              grimblast = lib.getExe pkgs.grimblast;
              hyprpicker = lib.getExe pkgs.hyprpicker;
              playerctl = lib.getExe pkgs.playerctl;
              brightnessctl = lib.getExe pkgs.brightnessctl;
              wpctl = lib.getExe' pkgs.wireplumber "wpctl";
            }
          }\n"
          + builtins.readFile ./lua/apps.lua
        )
        (lib.mkOrder 2000 "return M\n")
      ];
      "03-keybinds" = ./lua/keybinds.lua;
      "04-rules" = ./lua/rules.lua;
      "05-monitors" = ./lua/monitors.lua;
      "08-plugins" = ./lua/plugins.lua;
    };
  };

  home.packages = with pkgs; [
    # cmd-polkit # TODO # Polkit agent
    brightnessctl # Screen brightness control
    grimblast # Screenshot tool
    hyprpicker # Color picker
    hyprpolkitagent # Remove this once cmd-polkit is implemented # Polkit agent
    playerctl # Media player control
    wl-clipboard # Clipboard manager
  ];

  xdg.configFile."uwsm/env".source = ./uwsm-env;
}
