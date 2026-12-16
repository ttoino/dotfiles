# The NixOS PAM module would regenerate every service in /etc/pam.d, so only
# services that set `text` are written
{
  config,
  lib,
  pkgs,
  ...
}:
let
  services = config.security.pam.services;
  withText = lib.filterAttrs (_name: service: service ? text) services;
  # The distribution's sudo has PAM services of its own
  distributionSudo = lib.optionals config.security.sudo.enable [
    "sudo"
    "sudo-i"
  ];
  withoutText = lib.filterAttrs (
    name: service: !(service ? text) && !(lib.elem name distributionSudo)
  ) services;
in
{
  environment.etc = lib.mapAttrs' (
    name: service: lib.nameValuePair "pam.d/${name}" { inherit (service) text; }
  ) withText;

  # Nix-built PAM modules look for their password helper here, as on NixOS
  security.wrappers = lib.mkIf (withText != { }) {
    unix_chkpwd = {
      setuid = true;
      owner = "root";
      group = "root";
      source = "${pkgs.pam}/bin/unix_chkpwd";
    };
  };

  warnings = lib.mapAttrsToList (
    name: _service:
    "nixos-compat: security.pam.services.${name} is ignored on system-manager hosts, only services that set `text` are supported"
  ) withoutText;
}
