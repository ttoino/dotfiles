{ lib, pkgs, ... }:
let
  copy-envrc = pkgs.writeCommand {
    name = "copy-envrc";
    script = ./copy-envrc.sh;
  };
  prune-direnv-layouts = pkgs.writeCommand {
    name = "prune-direnv-layouts";
    script = ./prune-direnv-layouts.sh;
  };
in
{
  programs = {
    direnv = {
      enable = true;
      nix-direnv.enable = true;

      stdlib = lib.concatStringsSep "\n" [
        (builtins.readFile ./layout-dir.sh)
        (builtins.readFile ./use-ooo.sh)
      ];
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

  systemd.user = {
    services.prune-direnv-layouts = {
      Unit.Description = "Prune stale direnv layout caches";
      Service = {
        Type = "oneshot";
        ExecStart = lib.getExe prune-direnv-layouts;
      };
    };

    timers.prune-direnv-layouts = {
      Unit.Description = "Prune stale direnv layout caches";
      Timer = {
        OnCalendar = "daily";
        Persistent = true;
      };
      Install.WantedBy = [ "timers.target" ];
    };
  };

  home.packages = [ pkgs.mkenvrc ];
}
