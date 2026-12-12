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
    opencode
    vscode
    ssh
    wireshark
  ];
}
