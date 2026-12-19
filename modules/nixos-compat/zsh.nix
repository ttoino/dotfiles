# /etc/zshrc may belong to the Nix installer, so the interactive settings go
# to Home Manager. On NixOS /etc/zshrc runs before ~/.zshrc, hence the early
# order
{ config, lib, ... }:
let
  cfg = config.programs.zsh;
in
{
  options.programs.zsh = {
    enable = lib.mkEnableOption "zsh";

    shellAliases = lib.mkOption {
      type = with lib.types; attrsOf str;
      default = { };
    };

    promptInit = lib.mkOption {
      type = lib.types.lines;
      default = "";
    };

    interactiveShellInit = lib.mkOption {
      type = lib.types.lines;
      default = "";
    };
  };

  config = lib.mkIf cfg.enable {
    # Nix's zsh reads /etc/zprofile rather than the distribution's /etc/zsh, so
    # login shells would otherwise miss /etc/profile.d and system-manager's PATH
    environment.etc.zprofile.text = "emulate sh -c '. /etc/profile'\n";

    home-manager.sharedModules = [
      {
        programs.zsh = {
          inherit (cfg) shellAliases;

          initContent = lib.mkOrder 400 ''
            ${cfg.interactiveShellInit}
            ${cfg.promptInit}
          '';
        };
      }
    ];
  };
}
