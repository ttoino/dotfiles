# system-manager only installs the system units of systemd.packages, and NixOS
# also links their user units into /etc/systemd/user
{ config, pkgs, ... }:
{
  environment.etc."systemd/user".source =
    pkgs.runCommand "nixos-compat-user-units" { inherit (config.systemd) packages; }
      ''
        shopt -s nullglob
        mkdir -p $out
        for package in $packages; do
          for unit in $package/lib/systemd/user/*; do
            ln -s $unit $out/
          done
        done
      '';
}
