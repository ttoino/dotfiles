{ modules, ... }:
{
  modules = with modules; [
    bluetooth
    cursor
    fonts
    gdm
    gui-apps
    kitty
    mopidy
    mpris
    network-manager
    printing
    proxy
    rescrobbled
    sound
    theming
  ];
}
