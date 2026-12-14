{ lib, pkgs, ... }:
let
  copy-envrc = pkgs.writeShellApplication {
    name = "copy-envrc";
    text = builtins.readFile ./copy-envrc.sh;
  };
in
{
  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;

    stdlib = builtins.readFile ./use-ooo.sh;
  };

  home.packages = [ pkgs.mkenvrc ];

  # Configured hooks run besides the repository's own, even with a local
  # core.hooksPath
  programs.git.settings.hook.copy-envrc = {
    event = "post-checkout";
    command = lib.getExe copy-envrc;
  };

  # .envrc files are per user, so they stay out of every repository
  programs.git.ignores = [
    ".direnv/"
    ".envrc"
  ];
}
