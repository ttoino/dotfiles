# The distribution runs NetworkManager, so only its settings are written, to
# a drop-in
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.networking.networkmanager;
  ini = pkgs.formats.ini { };
in
{
  options.networking.networkmanager = {
    enable = lib.mkEnableOption "the distribution's NetworkManager settings";

    settings = lib.mkOption {
      inherit (ini) type;
      default = { };
      example.connection."wifi.powersave" = 2;
      description = "NetworkManager.conf(5) sections.";
    };
  };

  config.environment.etc."NetworkManager/conf.d/50-nixos-compat.conf" = lib.mkIf (
    cfg.enable && cfg.settings != { }
  ) { source = ini.generate "50-nixos-compat.conf" cfg.settings; };
}
