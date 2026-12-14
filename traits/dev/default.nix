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
    opencode
    projects
    vscode
    ssh
    wireshark
  ];
}
