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

    formatter.shfmt.includes = [ "*.zsh" ];
  };
}
