# The distribution runs BlueZ, and BlueZ has no drop-in directory, so its
# main.conf is replaced
{ config, lib, ... }:
let
  cfg = config.hardware.bluetooth;
in
{
  options.hardware.bluetooth = {
    enable = lib.mkEnableOption "the distribution's BlueZ settings";

    powerOnBoot = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to power up the default controller on boot.";
    };

    settings = lib.mkOption {
      type =
        with lib.types;
        attrsOf (
          attrsOf (oneOf [
            bool
            int
            str
          ])
        );
      default = { };
      example.General.Experimental = true;
      description = "main.conf sections.";
    };
  };

  config.environment.etc."bluetooth/main.conf" = lib.mkIf cfg.enable {
    text = lib.generators.toINI { } (
      lib.recursiveUpdate cfg.settings { Policy.AutoEnable = cfg.powerOnBoot; }
    );
    replaceExisting = true;
  };
}
