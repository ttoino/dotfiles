{ lib, pkgs, ... }:
let
  ppdEnableActions = pkgs.writeShellApplication {
    name = "ppd-enable-actions";
    runtimeInputs = [ pkgs.power-profiles-daemon ];
    text = builtins.readFile ./ppd-enable-actions.sh;
  };
in
{
  services.upower.enable = true;
  services.power-profiles-daemon.enable = true;

  # Enable PPD's built-in AMD GPU power actions
  systemd.services.power-profiles-daemon-actions = {
    description = "Enable power-profiles-daemon AMD GPU actions";
    wantedBy = [ "multi-user.target" ];
    after = [ "power-profiles-daemon.service" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      Restart = "on-failure";
      RestartSec = "5";
      ExecStart = lib.getExe ppdEnableActions;
    };
  };

  services.udev.extraRules = ''
    SUBSYSTEM=="power_supply", ATTR{online}=="1", RUN+="${pkgs.power-profiles-daemon}/bin/powerprofilesctl set performance"
    SUBSYSTEM=="power_supply", ATTR{online}=="0", RUN+="${pkgs.power-profiles-daemon}/bin/powerprofilesctl set power-saver"
  '';
}
