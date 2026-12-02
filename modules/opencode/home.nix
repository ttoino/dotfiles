{
  config,
  lib,
  pkgs,
  ...
}:
let
  agentsPlugin = pkgs.runCommand "opencode-agents-plugin" { } ''
    mkdir -p $out
    cp -r ${./plugins/agents}/. $out/
    rm -rf $out/node_modules
    chmod +x $out/agents-shell.sh
    ln -s agents-shell.sh $out/bash
    ln -s agents-shell.sh $out/sh
    ln -s agents-shell.sh $out/zsh
  '';
in
{
  programs.opencode = {
    enable = true;
    context = ./AGENTS.md;
    extraPackages = with pkgs; [ systemd ];

    cli = {
      attention = {
        notifications = true;
        sound = true;
      };
      session = {
        image_preview = true;
        scrollbar = true;
        verbosity = "low";
      };
      settings = false;
      tabs = {
        layout = "vertical";
      };
    };

    settings = {
      mcp = {
        servers = {
          firefox = {
            type = "local";
            command = [
              "${pkgs.firefox-devtools-mcp}/bin/firefox-devtools-mcp"
              "--headless"
              "--viewport"
              "1280x720"
            ];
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

      plugins = [ "${agentsPlugin}" ];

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
        ];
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
      ExecStartPre = lib.mkIf (config.ooo.opencode.passwordFile != null) (
        pkgs.writeShellScript "opencode-service-pre" ''
          password=$(cat "${config.ooo.opencode.passwordFile}")
          mkdir -p "${config.xdg.configHome}/opencode"
          ${pkgs.jq}/bin/jq -n \
            --arg password "$password" \
            '{password: $password}' \
            > "${config.xdg.configHome}/opencode/service.json"
          chmod 600 "${config.xdg.configHome}/opencode/service.json"
        ''
      );
      ExecStart = "${config.programs.opencode.package}/bin/opencode serve --service";
      ExecStop = "${config.programs.opencode.package}/bin/opencode service stop";
      Restart = "on-failure";
    };
    Install.WantedBy = [ "default.target" ];
  };
}
