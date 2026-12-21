{
  host,
  kind,
  lib,
  pkgs,
  username,
  ...
}:
{
  imports = [
    ./common.nix
    ./home-manager.nix
  ];

  networking.hostName = host;

  # https://nixos.org/manual/nixos/stable/options#opt-system.stateVersion
  system.stateVersion = "26.05";

  nix.settings = {
    experimental-features = [
      "flakes"
      "nix-command"
    ];

    substituters = [
      "https://nix-community.cachix.org"
      "https://toino.cachix.org"
    ];
    trusted-public-keys = [
      "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
      "toino.cachix.org-1:CYUAqEsSPuH1mEtyiqq7nGdYq7LGD9nXQdvdQbNuGR8="
    ];
    trusted-substituters = [
      "https://nix-community.cachix.org"
      "https://toino.cachix.org"
    ];
    trusted-users = [ username ];
  };

  nixpkgs.config.allowUnfree = true;

  hardware.enableAllFirmware = true;

  # Timezone
  time.timeZone = lib.mkDefault "Europe/Lisbon";

  # Locale
  i18n = {
    defaultLocale = "en_US.UTF-8";
    extraLocaleSettings = {
      # LC_* variables
    };
  };
}
// lib.optionalAttrs (kind == "nixos") {
  # Use most recent kernel
  boot.kernelPackages = pkgs.linuxPackages_latest;
}
