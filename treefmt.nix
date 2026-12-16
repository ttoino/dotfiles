{ pkgs, ... }:
let
  luarc = pkgs.writeText "luarc.json" (
    builtins.toJSON (
      (builtins.fromJSON (builtins.readFile ./.luarc.json))
      // {
        "workspace.library" = [ "${pkgs.hyprland}/share/hypr/stubs" ];
      }
    )
  );

  lualsCheck = pkgs.writeShellApplication {
    name = "luals-check";
    runtimeInputs = [ pkgs.lua-language-server ];
    text = builtins.readFile ./luals-check.sh;
  };
in
{
  projectRootFile = "flake.nix";

  programs = {
    deadnix.enable = true;
    nixf-diagnose.enable = true;
    nixfmt.enable = true;
    statix.enable = true;

    oxfmt.enable = true;

    actionlint.enable = true;
    yamllint = {
      enable = true;
      settings = {
        extends = "default";
        rules = {
          document-start = "disable";
          truthy.check-keys = false;
        };
      };
    };

    pyright.enable = true;
    ruff-check = {
      enable = true;
      extendSelect = [ "I" ];
    };
    ruff-format = {
      enable = true;
      lineLength = 79;
    };

    shellcheck.enable = true;
    shfmt = {
      enable = true;
      indent_size = 4;
    };

    stylua = {
      enable = true;
      settings = {
        column_width = 80;
        indent_type = "Spaces";
        sort_requires.enabled = true;
      };
    };
  };

  settings = {
    excludes = [
      "_sources/*"
      "**/*.lock"
      "**/package-lock.json"
      "**/pnpm-lock.yaml"
    ];

    formatter = {
      luals-check = {
        command = "${lualsCheck}/bin/luals-check";
        options = [ "${luarc}" ];
        includes = [ "*.lua" ];
      };
      oxlint = {
        command = "${pkgs.oxlint}/bin/oxlint";
        options = [ "--deny-warnings" ];
        includes = [
          "*.cjs"
          "*.js"
          "*.jsx"
          "*.mjs"
          "*.ts"
          "*.tsx"
        ];
      };
      shellcheck.includes = [ "*.zsh" ];
      shfmt.includes = [ "*.zsh" ];
    };
  };
}
