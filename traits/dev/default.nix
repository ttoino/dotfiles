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
    vscode
    ssh
    wireshark
  ];
}
