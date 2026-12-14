{ config, lib, ... }:
{
  options.ooo = {
    opencode = {
      passwordFile = lib.mkOption {
        type = with lib.types; nullOr str;
        default = null;
        example = "/run/user/1000/agenix/opencode-server-password";
        description = ''
          File with the password of the OpenCode service. When null, OpenCode
          generates one.
        '';
      };

      jira = lib.mkOption {
        type =
          with lib.types;
          nullOr (submodule {
            options = {
              url = lib.mkOption {
                type = str;
                example = "https://jira.example.com";
                description = "Base URL of the Jira server.";
              };

              header = lib.mkOption {
                type = str;
                default = "Authorization";
                description = "Request header that carries the token.";
              };

              tokenCommand = lib.mkOption {
                type = listOf str;
                example = [
                  "pass"
                  "show"
                  "jira-token"
                ];
                description = ''
                  Command that prints the header's value. It has to be in
                  programs.opencode.extraPackages.
                '';
              };
            };
          });
        default = null;
        description = "Jira server whose tickets the links plugin follows.";
      };
    };

    projects = {
      directory = lib.mkOption {
        type = lib.types.str;
        default = "${config.home.homeDirectory}/Projects";
        description = "Where repositories are cloned, as <host>/<owner>/<repo>.";
      };

      hosts = lib.mkOption {
        type = lib.types.attrsOf (
          lib.types.submodule {
            options = {
              domain = lib.mkOption {
                type = lib.types.str;
                example = "gitlab.gnome.org";
                description = "Domain of the repositories' URLs.";
              };

              forge = lib.mkOption {
                type = lib.types.enum [
                  "github"
                  "gitlab"
                ];
                description = "Kind of forge, which decides the CLI used with it.";
              };

              stripPrefix = lib.mkOption {
                type = with lib.types; nullOr str;
                default = null;
                example = "company";
                description = "Top-level group left out of the path.";
              };
            };
          }
        );
        default = { };
        description = "Forges, keyed by the directory their repositories go in.";
      };

      worktrees = lib.mkOption {
        type = with lib.types; listOf str;
        default = [ "scratch" ];
        description = ''
          Directories, relative to directory, with worktrees as
          <name>/<repo>. Their .envrc files are trusted.
        '';
      };

      trusted = lib.mkOption {
        type = with lib.types; listOf str;
        default = [ ];
        example = [ "github/me" ];
        description = ''
          Directories, relative to directory, whose .envrc files direnv loads
          without `direnv allow`. Only list owners whose code you trust.
        '';
      };

      npmTokenCommand = lib.mkOption {
        type = with lib.types; nullOr str;
        default = null;
        description = ''
          Command that prints an NPM_TOKEN, run by update-projects before
          installing dependencies when NPM_TOKEN is unset.
        '';
      };

      updateSchedule = lib.mkOption {
        type = with lib.types; nullOr str;
        default = null;
        example = "Mon..Fri 09:00";
        description = ''
          When a timer runs update-projects, as a systemd calendar event. Runs
          missed while the machine was off happen at the next boot.
        '';
      };
    };
  };
}
