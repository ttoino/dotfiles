{
  config,
  inputs,
  kind,
  lib,
  pkgs,
  ...
}:
let
  servicePre = pkgs.writeCommand {
    name = "opencode-service-pre";
    script = ./service-pre.sh;
    runtimeInputs = [ pkgs.jq ];
  };

  system =
    if kind == "nixos" then
      "This machine runs **NixOS**, and its configuration is declarative."
    else
      "This machine runs another Linux distribution, with its system and user configuration managed declaratively by Nix (system-manager and Home Manager).";

  agentsPlugin = pkgs.runCommand "opencode-agents-plugin" { } ''
    mkdir -p $out
    cp -r ${./plugins/agents}/. $out/
    rm -rf $out/node_modules
    chmod +x $out/agents-shell.sh
    ln -s agents-shell.sh $out/bash
    ln -s agents-shell.sh $out/sh
    ln -s agents-shell.sh $out/zsh
  '';

  tabOrderPlugin = lib.fileset.toSource {
    root = ./plugins/tab-order;
    fileset = lib.fileset.unions [
      ./plugins/tab-order/package.json
      ./plugins/tab-order/order.ts
      ./plugins/tab-order/tui.ts
    ];
  };

  linksPlugin = lib.fileset.toSource {
    root = ./plugins/links;
    fileset = lib.fileset.unions [
      ./plugins/links/package.json
      ./plugins/links/changes.ts
      ./plugins/links/forges.ts
      ./plugins/links/index.ts
      ./plugins/links/items.ts
      ./plugins/links/rows.ts
      ./plugins/links/rpc.ts
      ./plugins/links/snapshot.ts
      ./plugins/links/tui.tsx
      ./plugins/links/watch.ts
    ];
  };
in
{
  home = {
    # One database however opencode was installed
    sessionVariables.OPENCODE_DISABLE_CHANNEL_DB = "1";

    # OpenCode's database never shrinks on its own
    packages = with pkgs; [ compact-opencode-db ];
  };

  programs.opencode = {
    enable = true;
    # Text, so other modules and layers can add their sections after it
    context = builtins.replaceStrings [ "@system@" ] [ system ] (builtins.readFile ./context.md);
    extraPackages =
      with pkgs;
      [
        systemd
        agent-desktop
        # The links plugin reads the forges with their CLIs
        gh
        git
        glab
      ]
      # The shell wrapper loads .envrc files, which needs direnv and nix-direnv's nix
      ++ lib.optionals config.programs.direnv.enable [
        config.programs.direnv.package
        pkgs.nix
      ];

    cli = {
      attention = {
        notifications = true;
        sound = true;
      };
      session = {
        agent_model = "shared";
        image_preview = true;
        scrollbar = true;
        verbosity = "low";
      };
      settings = false;
      tabs = {
        layout = "vertical";
        scope = "global";
      };
      plugins = [ "${tabOrderPlugin}" ];
    };

    settings = {
      permissions = [
        {
          action = "agent-desktop_desktop_request_host";
          resource = "*";
          effect = "deny";
        }
      ];

      mcp = {
        servers = {
          agent-desktop = {
            type = "local";
            command = [ "${pkgs.agent-desktop}/bin/agent-desktop-mcp" ];
            environment.AGENT_DESKTOP_RUNTIME = "${inputs.agent-desktop-runtime.packages.${pkgs.stdenv.hostPlatform.system}.default
            }";
          };
          browse = {
            type = "local";
            command = [
              "${pkgs.browse}/bin/browse"
              "mcp"
            ];
            pool = true;
            # Nix updates it
            environment.OPENCODE_BROWSER_AUTO_UPDATE = "off";
          };
          github = {
            type = "local";
            command = [
              "${pkgs.github-mcp-server}/bin/github-mcp-server"
              "stdio"
            ];
            # Needs a token
            disabled = lib.mkDefault true;
          };
          nix = {
            type = "local";
            command = [ "${pkgs.mcp-nixos}/bin/mcp-nixos" ];
          };
        };
      };

      plugins = [
        "${agentsPlugin}"
        {
          package = "${linksPlugin}";
          options = {
            forges = lib.mapAttrsToList (_: host: {
              inherit (host) domain forge;
            }) config.ooo.projects.hosts;
            inherit (config.ooo.opencode) jira;
          };
        }
      ];

      skills =
        let
          anthropic = pkgs.sources.anthropic-skills.src;
          cloudflare = pkgs.sources.cloudflare-skills.src;
          mattpocock = pkgs.sources.mattpocock-skills.src;
        in
        [
          "${cloudflare}/skills/cloudflare"
          "${cloudflare}/skills/cf-cli"
          "${cloudflare}/skills/wrangler"

          "${anthropic}/skills/frontend-design"
          "${anthropic}/skills/skill-creator"

          "${mattpocock}/skills/engineering/code-review"
          "${mattpocock}/skills/engineering/codebase-design"
          "${mattpocock}/skills/engineering/prototype"
          "${mattpocock}/skills/engineering/research"
          "${mattpocock}/skills/engineering/tdd"
          "${mattpocock}/skills/productivity/grilling"
          "${mattpocock}/skills/productivity/writing-for-agents"
        ]
        ++ map (name: ./skills + "/${name}") (builtins.attrNames (builtins.readDir ./skills));
    };
  };

  systemd.user.services.opencode = {
    Unit = {
      Description = "OpenCode built-in service";
      After = [
        "network.target"
        "agenix.service"
      ];
    };
    Service = {
      Type = "simple";
      Slice = "agents.slice";
      OOMPolicy = "continue";
      ExecStartPre = lib.mkIf (
        config.ooo.opencode.passwordFile != null
      ) "${lib.getExe servicePre} ${config.ooo.opencode.passwordFile} ${config.xdg.configHome}/opencode";
      ExecStart = "${config.programs.opencode.package}/bin/opencode serve --service";
      ExecStop = "${config.programs.opencode.package}/bin/opencode service stop";
      Restart = "on-failure";
    };
    Install.WantedBy = [ "default.target" ];
  };
}
