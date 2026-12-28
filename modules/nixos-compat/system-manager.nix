{
  lib,
  nixosModulesPath,
  system-manager,
  ...
}:
{
  imports = [
    ./agenix.nix
    ./autologin.nix
    ./bluetooth.nix
    ./btrbk.nix
    ./caddy.nix
    ./dbus.nix
    ./docker.nix
    ./docs.nix
    ./gpu.nix
    ./hosts.nix
    ./hyprland.nix
    ./locale.nix
    ./logind.nix
    ./networkmanager.nix
    ./oomd.nix
    ./pam.nix
    ./portal.nix
    ./stubs.nix
    ./sudo.nix
    ./systemd-user.nix
    ./udev.nix
    ./users.nix
    ./zsh.nix

    # Leaf NixOS modules that only produce systemd units and /etc files
    "${nixosModulesPath}/programs/wireshark.nix"
    "${nixosModulesPath}/services/hardware/acpid.nix"
    "${nixosModulesPath}/services/misc/nix-gc.nix"
  ];

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";

  environment = {
    systemPackages = [ system-manager ];

    # Linked by NixOS's xdg modules, which system-manager doesn't import, and
    # home-manager's xdg.portal needs them in /etc/profiles/per-user
    pathsToLink = [
      "/share/applications"
      "/share/xdg-desktop-portal"
    ];

    # Distributions ship /usr/lib/environment.d/99-environment.conf ->
    # /etc/environment, which overwrites PATH after 10-system-manager.conf and
    # 10-home-manager.conf
    etc."environment.d/999-nixos-compat.conf".text = ''
      PATH=${
        lib.concatStringsSep ":" [
          "/run/wrappers/bin"
          "/etc/profiles/per-user/\${USER}/bin"
          "/run/system-manager/sw/bin"
          "/nix/var/nix/profiles/default/bin"
          "\${PATH}"
        ]
      }
    '';
  };

  nix = {
    enable = true;

    # Upstream Nix installers create the nixbld group and build users
    settings.build-users-group = lib.mkDefault "nixbld";
  };

  home-manager.sharedModules = [
    { targets.genericLinux.enable = true; }
  ];
}
