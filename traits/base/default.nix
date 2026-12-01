{ modules, ... }:
{
  modules = with modules; [
    base
    boot
    btrbk
    catppuccin
    cli-apps
    lsd
    ooo
    secrets
    users
    yazi
    zsh
  ];
}
