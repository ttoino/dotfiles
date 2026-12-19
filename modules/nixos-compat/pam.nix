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

  # Nix's PAM can't parse the distribution's @include lines, so services that
  # include login get a password stack built from Nix's modules instead
  unix = "${pkgs.pam}/lib/security/pam_unix.so";
  login = lib.concatMapStrings (type: "${type} required ${unix}\n") [
    "auth"
    "account"
    "password"
    "session"
  ];
  includesLogin =
    line:
    builtins.match "[[:space:]]*([a-z-]+)[[:space:]]+(include|substack)[[:space:]]+login[[:space:]]*" line;
  translate =
    text:
    lib.concatMapStringsSep "\n" (
      line:
      let
        match = includesLogin line;
      in
      if match == null then
        line
      else
        "${builtins.elemAt match 0} ${builtins.elemAt match 1} nixos-compat-login"
    ) (lib.splitString "\n" text);
in
{
  environment.etc =
    lib.mapAttrs' (
      name: service: lib.nameValuePair "pam.d/${name}" { text = translate service.text; }
    ) withText
    // lib.optionalAttrs (withText != { }) { "pam.d/nixos-compat-login".text = login; };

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
