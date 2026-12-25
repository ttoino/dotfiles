{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.ooo.projects;
  inDirectory = map (dir: "${cfg.directory}/${dir}");

  # Writable, since the global Git config is read-only
  maintenanceConfig = "${config.xdg.stateHome}/git/maintenance.gitconfig";

  home = config.home.homeDirectory;
  directory =
    if lib.hasPrefix home cfg.directory then
      "~" + lib.removePrefix home cfg.directory
    else
      cfg.directory;
  describeHost =
    name:
    let
      host = cfg.hosts.${name};
    in
    "- `${name}`: ${host.domain}"
    + lib.optionalString (
      host.stripPrefix != null
    ) ", without the top-level `${host.stripPrefix}` group";
in
{
  ooo.projects.hosts = {
    freedesktop = {
      domain = "gitlab.freedesktop.org";
      forge = "gitlab";
    };
    github = {
      domain = "github.com";
      forge = "github";
    };
    gnome = {
      domain = "gitlab.gnome.org";
      forge = "gitlab";
    };
  };

  home = {
    packages = with pkgs; [
      pclone
      update-projects
    ];

    activation.projects =
      lib.hm.dag.entryAfter [ "writeBoundary" ]
        "run mkdir -p ${
          lib.escapeShellArgs (
            [
              cfg.directory
              (dirOf maintenanceConfig)
            ]
            ++ inDirectory (builtins.attrNames cfg.hosts ++ cfg.worktrees)
          )
        }";
  };

  xdg.configFile."projects/config.json".text = builtins.toJSON {
    inherit (cfg)
      directory
      hosts
      npmTokenCommand
      worktrees
      ;
    inherit maintenanceConfig;
  };

  programs = {
    git = {
      maintenance.enable = true;
      includes = [ { path = maintenanceConfig; } ];
      # Geometric repacks also collect unreachable objects, which the incremental
      # strategy never does; it has no prefetch, so that is added
      settings.maintenance = {
        strategy = "geometric";
        prefetch = {
          enabled = true;
          schedule = "hourly";
        };
      };
    };

    opencode = {
      # After the general guide, before later layers' additions
      context = lib.mkOrder 1200 (
        builtins.replaceStrings
          [ "@directory@" "@hosts@" "@worktrees@" ]
          [
            directory
            (lib.concatMapStringsSep "\n" describeHost (builtins.attrNames cfg.hosts))
            (lib.concatStringsSep " and " (map (dir: "`${directory}/${dir}`") cfg.worktrees))
          ]
          (builtins.readFile ./context.md)
      );

      settings.skills = map (name: ./skills + "/${name}") (
        builtins.attrNames (builtins.readDir ./skills)
      );
    };

    # The trailing slash keeps github/me from also trusting github/me-too
    direnv.config.whitelist.prefix = map (dir: "${dir}/") (inDirectory (cfg.trusted ++ cfg.worktrees));
  };

  systemd.user = {
    services = {
      # Background prefetches shouldn't compete with interactive work
      "git-maintenance@".Service = {
        Nice = 19;
        IOSchedulingClass = "idle";
      };

      update-projects = lib.mkIf (cfg.updateSchedule != null) {
        Unit = {
          Description = "Update the repositories in ${directory}";
          After = [ "network-online.target" ];
          Wants = [ "network-online.target" ];
        };
        Service = {
          Type = "oneshot";
          ExecStart = lib.getExe pkgs.update-projects;
          Nice = 19;
          IOSchedulingClass = "idle";
        };
      };
    };

    timers.update-projects = lib.mkIf (cfg.updateSchedule != null) {
      Unit.Description = "Update the repositories in ${directory}";
      Timer = {
        OnCalendar = cfg.updateSchedule;
        Persistent = true;
        RandomizedDelaySec = "10min";
      };
      Install.WantedBy = [ "timers.target" ];
    };
  };
}
