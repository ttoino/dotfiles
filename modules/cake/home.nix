{
  inputs,
  lib,
  pkgs,
  ...
}:
let
  ags = inputs.ags.packages.${pkgs.stdenv.hostPlatform.system}.default;
  cake = inputs.cake.packages.${pkgs.stdenv.hostPlatform.system}.default;
in
{
  systemd.user.services.cake = {
    Unit = {
      Description = "Cake - Styled shell for Hyprland powered by AGS";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session-pre.target" ];
    };

    Service = {
      ExecStart = "${cake}/bin/cake";
      Restart = "on-failure";
      KillMode = "mixed";
    };

    Install = {
      WantedBy = [ "graphical-session.target" ];
    };
  };

  wayland.windowManager.hyprland.extraLuaFiles."06-cake".content =
    "local ags = \"${lib.getExe' ags "ags"}\"\n" + builtins.readFile ./cake.lua;

  home.packages = with pkgs; [
    ags
    cliphist
    libnotify
  ];

  services.cliphist.enable = true;
}
