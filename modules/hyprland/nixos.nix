{ lib, pkgs, ... }:
let
  lidHandler = pkgs.writeShellApplication {
    name = "hyprland-lid";
    runtimeInputs = with pkgs; [
      coreutils
      hyprland
      util-linux
    ];
    text = builtins.readFile ./lid.sh;
  };
in
{
  programs.hyprland = {
    enable = true;
    withUWSM = true;
  };

  services = {
    displayManager.defaultSession = "hyprland";

    # Let the monitors lua module own lid handling
    logind.settings.Login = {
      HandleLidSwitch = "ignore";
      HandleLidSwitchExternalPower = "ignore";
    };

    acpid = {
      enable = true;
      lidEventCommands = "${lib.getExe lidHandler} \"$1\"";
    };
  };

  nix.settings = {
    substituters = [ "https://hyprland.cachix.org" ];
    trusted-public-keys = [ "hyprland.cachix.org-1:a7pgxzMz7+chwVL3/pzj6jIBMioiJM7ypFP8PwtkuGc=" ];
    trusted-substituters = [ "https://hyprland.cachix.org" ];
  };
}
