# The distribution's /etc/zsh/zshrc isn't managed. On NixOS /etc/zshrc runs
# before ~/.zshrc, hence the early order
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

  config.home-manager.sharedModules = lib.mkIf cfg.enable [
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
}
