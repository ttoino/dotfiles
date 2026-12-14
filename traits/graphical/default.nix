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
    notify-failure
    printing
    proxy
    rescrobbled
    sound
    theming
  ];
}
