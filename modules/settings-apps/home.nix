{ pkgs, ... }:
{
  # The settings panels a full desktop would include
  home.packages = with pkgs; [
    blueman # Bluetooth manager
    pavucontrol # Volume control
    wdisplays # Display configuration
  ];
}
