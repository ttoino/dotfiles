{ modules, ... }:
{
  modules = with modules; [
    base
    boot
    btrbk
    catppuccin
    cli-apps
    lsd
    nixos-compat
    oomd
    ooo
    secrets
    users
    yazi
    zsh
  ];
}
