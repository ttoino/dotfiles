{ lib, pkgs, ... }:
let
  powerProfileMonitor = pkgs.writeCommand {
    name = "power-profile-monitor";
    runtimeInputs = with pkgs; [
      dbus
      gawk
      hyprland
    ];
    script = ./power-profile-monitor.sh;
  };
in
{
  systemd.user.services.power-profile-monitor = {
    Unit = {
      Description = "Notify Hyprland of power profile changes";
      After = [ "graphical-session.target" ];
    };

    Service = {
      Type = "simple";
      ExecStart = lib.getExe powerProfileMonitor;
      Restart = "always";
      RestartSec = "5";
    };

    Install = {
      WantedBy = [ "graphical-session.target" ];
    };
  };
}
