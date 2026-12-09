{ modules, ... }:
{
  modules = with modules; [
    agents
    direnv
    docker
    docs
    git
    neovim
    opencode
    vscode
    ssh
    wireshark
  ];
}
