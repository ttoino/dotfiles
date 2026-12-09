{ pkgs, ... }:
{
  programs = {
    chromium.enable = true; # Web browser
    libreoffice.enable = true; # Office suite
    obs-studio.enable = true; # Screen recording/streaming
  };

  home.packages = with pkgs; [
    blender # 3D modeling
    hunspell # Spell checker
    hunspellDicts.pt_PT # Portuguese spell checker
    jellyfin-desktop # Jellyfin media player
  ];
}
