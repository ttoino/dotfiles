{ lib, username, ... }:
{
  # The Switch is aarch64, while system-manager's nixos-compat defaults to x86_64
  nixpkgs.hostPlatform = "aarch64-linux";

  users.users.${username}.extraGroups = [
    "audio"
    "video"
  ];

  # The Switchroot Ubuntu image's root uses ext4, not btrfs
  services.btrbk.instances = lib.mkForce { };
}
