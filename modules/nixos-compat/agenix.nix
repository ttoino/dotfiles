# With systemd.sysusers.enable, agenix decrypts in units instead of NixOS
# activation scripts. Units wanted by sysinit.target only start at boot, so
# they also start with system-manager.target
{
  config,
  lib,
  options,
  ...
}:
{
  # agenix still defines its scripts, under a condition that is false here
  options.system.activationScripts =
    lib.genAttrs
      [
        "agenix"
        "agenixChown"
        "agenixInstall"
        "agenixNewGeneration"
      ]
      (
        _name:
        lib.mkOption {
          type = lib.types.raw;
          visible = false;
        }
      );

  config = lib.optionalAttrs (options ? age) {
    systemd.services = lib.mkIf config.age.enable {
      agenix-install-secrets.wantedBy = [ "system-manager.target" ];
      agenix-chown = {
        wantedBy = [ "system-manager.target" ];
        after = [ "nixos-compat-sysusers.service" ];
      };
    };
  };
}
