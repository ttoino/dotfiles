{ modules, ... }:
{
  modules = with modules; [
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
