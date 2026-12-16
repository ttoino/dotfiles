{ config, lib, ... }:
let
  cfg = config.services.logind;

  toValue =
    value:
    if value == true then
      "yes"
    else if value == false then
      "no"
    else
      toString value;
in
{
  options.services.logind.settings = lib.mkOption {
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
    description = "logind.conf(5) sections, written to a drop-in.";
  };

  config.environment.etc."systemd/logind.conf.d/50-system-manager.conf" =
    lib.mkIf (cfg.settings != { })
      {
        text = lib.generators.toINI {
          mkKeyValue = lib.generators.mkKeyValueDefault { mkValueString = toValue; } "=";
        } cfg.settings;
      };
}
