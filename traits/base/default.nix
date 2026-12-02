{ modules, ... }:
{
  modules = with modules; [
    base
    boot
    btrbk
    catppuccin
    cli-apps
    lsd
    oomd
    ooo
    secrets
    users
    yazi
    zsh
  ];
}
