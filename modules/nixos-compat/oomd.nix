# The distribution runs systemd-oomd, so the settings go to drop-ins on its
# own slices and oomd.conf. system-manager can't write drop-ins itself
{ config, lib, ... }:
let
  cfg = config.systemd.oomd;

  sliceDropIn =
    enable:
    lib.mkIf (cfg.enable && enable) {
      text = ''
        [Slice]
        ManagedOOMMemoryPressure=kill
        ManagedOOMMemoryPressureLimit=80%
      '';
    };
in
{
  options.systemd.oomd = {
    enable = lib.mkEnableOption "the distribution's systemd-oomd settings" // {
      default = true;
    };
    enableRootSlice = lib.mkEnableOption "oomd on the root slice";
    enableSystemSlice = lib.mkEnableOption "oomd on the system slice";
    enableUserSlices = lib.mkEnableOption "oomd on all user slices";

    settings.OOM = lib.mkOption {
      type = with lib.types; attrsOf str;
      default = { };
      example.DefaultMemoryPressureLimit = "60%";
      description = "oomd.conf(5) settings.";
    };
  };

  config.environment.etc = {
    "systemd/oomd.conf.d/50-nixos-compat.conf" = lib.mkIf (cfg.enable && cfg.settings.OOM != { }) {
      text = lib.generators.toINI { } cfg.settings;
    };

    "systemd/system/-.slice.d/50-nixos-compat.conf" = sliceDropIn cfg.enableRootSlice;
    "systemd/system/system.slice.d/50-nixos-compat.conf" = sliceDropIn cfg.enableSystemSlice;
    "systemd/system/user.slice.d/50-nixos-compat.conf" = sliceDropIn cfg.enableUserSlices;
    "systemd/user/slice.d/50-nixos-compat.conf" = sliceDropIn cfg.enableUserSlices;
  };
}
