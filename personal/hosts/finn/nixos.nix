{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
{
  imports = [
    inputs.nixos-hardware.nixosModules.framework-16-7040-amd
    ./disk.nix
    ./hardware.nix
  ];

  age.rekey = {
    hostPubkey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOZ9mQgp3rD+KKGz9sMvzVEIzIFEng7es16TwDYyD+E9 root@nixos";
    localStorageDir = ./secrets/nixos;
  };

  # ROCm support for blender
  nixpkgs.config.rocmSupport = true;

  # Framework tools
  environment.systemPackages = with pkgs; [
    fw-ectool
    framework-tool
  ];

  # Firmware updates
  services.fwupd.enable = true;

  # Dual boot
  boot.loader.grub.extraEntries = lib.mkBefore ''
    menuentry "Windows" --class windows11 {
      insmod part_gpt
      insmod fat
      insmod chain
      search --no-floppy --fs-uuid --set=root BABE-DAE8
      chainloader /EFI/Microsoft/Boot/bootmgfw.efi
    }
  '';

  # Wireguard
  age.secrets = {
    wireguard-private-key.rekeyFile = ./wireguard_private_key.age;
    wireguard-prismo-preshared-key.rekeyFile = ../../secrets/wireguard_finn_prismo_preshared_key.age;

    wireguard-nm-env = {
      rekeyFile = ./wireguard_nm_env.age;
      generator = {
        script = "env";
        dependencies = {
          inherit (config.age.secrets) wireguard-private-key wireguard-prismo-preshared-key;
        };
      };
    };
  };

  networking.networkmanager.ensureProfiles = {
    environmentFiles = [ config.age.secrets.wireguard-nm-env.path ];

    profiles.prismo = {
      connection = {
        id = "prismo";
        type = "wireguard";
        interface-name = "wg0";
        autoconnect = "false";
      };
      ipv4 = {
        address1 = "10.0.0.2/24";
        dns = "10.0.0.1;";
        dns-search = "${config.ooo.domain};";
        method = "manual";
        never-default = "true";
      };
      ipv6.method = "disabled";
      wireguard.private-key = "$WIREGUARD_PRIVATE_KEY";
      "wireguard-peer.b08qjhwHNUDhDHDHy5CePSDWMH5mVZn73LWGCWZdgHw=" = {
        endpoint = "prismo.${config.ooo.domain}:51820";
        allowed-ips = "10.0.0.1/24;";
        persistent-keepalive = 60;
        preshared-key = "$WIREGUARD_PRISMO_PRESHARED_KEY";
        preshared-key-flags = 0;
      };
    };
  };
}
