{ lib, pkgs, ... }:
let
  copy-envrc = pkgs.writeShellApplication {
    name = "copy-envrc";
    text = builtins.readFile ./copy-envrc.sh;
  };
in
{
  programs = {
    direnv = {
      enable = true;
      nix-direnv.enable = true;

      stdlib = builtins.readFile ./use-ooo.sh;
    };

    git = {
      # Configured hooks run besides the repository's own, even with a local
      # core.hooksPath
      settings.hook.copy-envrc = {
        event = "post-checkout";
        command = lib.getExe copy-envrc;
      };

      # .envrc files are per user, so they stay out of every repository
      ignores = [
        ".direnv/"
        ".envrc"
      ];
    };
  };

  home.packages = [ pkgs.mkenvrc ];
}
