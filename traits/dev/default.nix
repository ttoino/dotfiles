{ modules, ... }:
{
  modules = with modules; [
    agents
    dev-apps
    direnv
    docker
    docs
    git
    neovim
    nix-ld
    notify-failure
    opencode
    projects
    vscode
    ssh
    wireshark
  ];
}
