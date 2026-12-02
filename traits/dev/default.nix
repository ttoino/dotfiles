{ modules, ... }:
{
  modules = with modules; [
    agents
    android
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
