{
  inputs,
  lib,
  pkgs,
  ...
}:
let
  cake = inputs.cake.packages.${pkgs.stdenv.hostPlatform.system}.default;
in
{
  systemd.user.services.cake = {
    Unit = {
      Description = "Cake - Hyprland bar written in Rust";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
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
    "local cake = \"${lib.getExe' cake "cake"}\"\n" + builtins.readFile ./cake.lua;

  home.packages = with pkgs; [
    cliphist
    libnotify
  ];

  services.cliphist.enable = true;
}
