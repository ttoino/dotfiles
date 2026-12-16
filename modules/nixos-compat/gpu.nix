# Graphical Nix programs only look for GPU drivers in /run/opengl-driver
{
  config,
  lib,
  username,
  ...
}:
let
  gpu = config.home-manager.users.${username}.targets.genericLinux.gpu;
in
{
  systemd.tmpfiles.rules = lib.mkIf gpu.enable [ "L+ /run/opengl-driver - - - - ${gpu.drivers}" ];
}
