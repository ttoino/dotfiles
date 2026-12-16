{
  config,
  lib,
  nixosModulesPath,
  pkgs,
  ...
}:
let
  # btrbk runs sudo from PATH, and the distribution's is the setuid one
  sudo = pkgs.runCommand "distribution-sudo" { } ''
    mkdir -p $out/bin
    ln -s /usr/bin/sudo $out/bin/sudo
  '';
in
{
  imports = [ "${nixosModulesPath}/services/backup/btrbk.nix" ];

  systemd.services = lib.mapAttrs' (
    name: _instance: lib.nameValuePair "btrbk-${name}" { path = [ sudo ]; }
  ) config.services.btrbk.instances;
}
