{ inputs, pkgs, ... }:
{
  imports = [ inputs.nixos-vscode-server.homeModules.default ];

  programs.vscodium = {
    enable = true;
    package = pkgs.vscodium;

    profiles.default = {
      enableExtensionUpdateCheck = false;
      enableUpdateCheck = false;

      extensions = pkgs.nix4vscode.forVscodeVersion pkgs.vscodium.version [
        # Git
        "eamodio.gitlens"
        "github.vscode-github-actions"
        "github.vscode-pull-request-github"

        # Language Support
        "adpyke.vscode-sql-formatter"
        "docker.docker"
        "foxundermoon.shell-format"
        "golang.go"
        "haskell.haskell"
        "hashicorp.terraform"
        "james-yu.latex-workshop"
        "jnoortheen.nix-ide"
        "justusadam.language-haskell"
        "llvm-vs-code-extensions.vscode-clangd"
        "mads-hartmann.bash-ide-vscode"
        "myriad-dreamin.tinymist"
        "redhat.vscode-xml"
        "redhat.vscode-yaml"
        "rust-lang.rust-analyzer"
        "sumneko.lua"
        "tamasfe.even-better-toml"
        "timonwong.shellcheck"
        "theqtcompany.qt-core"
        "theqtcompany.qt-qml"
        "typescript-to-lua.vscode-typescript-to-lua"

        # Markdown
        "bierner.markdown-checkbox"
        "bierner.markdown-emoji"
        "bierner.markdown-footnotes"
        "bierner.markdown-mermaid"
        "bierner.markdown-preview-github-styles"
        "bierner.markdown-yaml-preamble"
        "bpruitt-goddard.mermaid-markdown-syntax-highlighting"
        "davidanson.vscode-markdownlint"
        "unifiedjs.vscode-mdx"
        "yzhang.markdown-all-in-one"

        # Python
        "charliermarsh.ruff"
        "detachhead.basedpyright"
        "ms-python.debugpy"
        "ms-python.python"
        "ms-python.vscode-python-envs"
        "ms-toolsai.jupyter"
        "ms-toolsai.jupyter-keymap"
        "ms-toolsai.jupyter-renderers"
        "ms-toolsai.vscode-jupyter-cell-tags"
        "ms-toolsai.vscode-jupyter-slideshow"

        # Web
        "arktypeio.arkdark"
        "astro-build.astro-vscode"
        "bradlc.vscode-tailwindcss"
        "dbaeumer.vscode-eslint"
        "ecmel.vscode-html-css"
        "esbenp.prettier-vscode"
        "jock.svg"
        "matthewpi.caddyfile-support"
        "meganrogge.template-string-converter"
        "ms-playwright.playwright"
        "orta.vscode-jest"
        "oxc.oxc-vscode"
        "pranaygp.vscode-css-peek"
        "svelte.svelte-vscode"
        "tobermory.es6-string-html"
        "vitest.explorer"
        "yoavbls.pretty-ts-errors"

        # Other
        "gruntfuggly.todo-tree"
        "kisstkondoros.vscode-gutter-preview"
        "mkhl.direnv"
        "ms-azuretools.vscode-containers"
        "ms-vsliveshare.vsliveshare"
        "ritwickdey.liveserver"
        "streetsidesoftware.code-spell-checker"
        "streetsidesoftware.code-spell-checker-portuguese"
        "vscodevim.vim"
      ];

      keybindings = [ ];

      userSettings = {
        # Editor
        "cSpell.language" = "en,pt";
        "editor.fontLigatures" = true;
        "editor.formatOnSave" = true;
        "editor.linkedEditing" = true;
        "editor.rulers" = [ 80 ];
        "editor.semanticHighlighting.enabled" = true;
        "files.autoSave" = "afterDelay";
        "vim.smartRelativeLine" = true;

        # Git
        "diffEditor.ignoreTrimWhitespace" = false;
        "git.autofetch" = true;
        "git.confirmSync" = false;
        "github.gitProtocol" = "ssh";
        "githubPullRequests.pullBranch" = "never";
        "scm.defaultViewMode" = "tree";

        # Language Support
        "json.schemaDownload.trustedDomains" = {
          "https://developer.microsoft.com/json-schemas/" = true;
          "https://json-schema.org/" = true;
          "https://json.schemastore.org/" = true;
          "https://models.dev/model-schema.json" = true;
          "https://opencode.ai/config.json" = true;
          "https://raw.githubusercontent.com/devcontainers/spec/" = true;
          "https://raw.githubusercontent.com/microsoft/vscode/" = true;
          "https://schemastore.azurewebsites.net/" = true;
          "https://www.schemastore.org/" = true;
        };
        "clangd.path" = "${pkgs.clang-tools}/bin/clangd";
        "docker.extension.enableComposeLanguageServer" = true;
        "haskell.manageHLS" = "PATH";
        "latex-workshop.docker.enabled" = true;
        "latex-workshop.docker.image.latex" = "ghcr.io/xu-cheng/texlive-full";
        "latex-workshop.formatting.latex" = "tex-fmt";
        "latex-workshop.formatting.tex-fmt.path" = "${pkgs.tex-fmt}/bin/tex-fmt";
        "Lua.misc.executablePath" = "${pkgs.lua-language-server}/bin/lua-language-server";
        "markdownlint.config" = {
          "MD033" = false;
        };
        "nix.enableLanguageServer" = true;
        "nix.formatterPath" = "${pkgs.nixfmt}/bin/nixfmt";
        "nix.serverPath" = "${pkgs.nil}/bin/nil";
        "nix.serverSettings" = {
          "nil" = {
            "formatting" = {
              "command" = [ "${pkgs.nixfmt}/bin/nixfmt" ];
            };
          };
        };
        "qt-qml.qmlls.customExePath" = "${pkgs.kdePackages.qtdeclarative}/bin/qmlls";
        "rust-analyzer.rustfmt.overrideCommand" = [ "${pkgs.rustfmt}/bin/rustfmt" ];
        "rust-analyzer.server.extraEnv" = {
          "CARGO" = "${pkgs.cargo}/bin/cargo";
          "CARGO_TARGET_X86_64_UNKNOWN_LINUX_GNU_LINKER" = "${pkgs.stdenv.cc}/bin/cc";
          "RUSTC" = "${pkgs.rustc}/bin/rustc";
        };
        "rust-analyzer.server.path" = "${pkgs.rust-analyzer}/bin/rust-analyzer";
        "tinymist.serverPath" = "${pkgs.tinymist}/bin/tinymist";
        "yaml.schemas" = {
          "https://raw.githubusercontent.com/docker/vscode-extension/6a88caada42b57090df7ce91ec2a6561b422afe1/misc/empty.json" =
            [
              "compose*y*ml"
              "docker-compose*y*ml"
            ];
        };
        "[dockerfile]" = {
          "editor.defaultFormatter" = "ms-azuretools.vscode-docker";
        };
        "[shellscript]" = {
          "editor.defaultFormatter" = "foxundermoon.shell-format";
        };
        "[sql]" = {
          "editor.defaultFormatter" = "adpyke.vscode-sql-formatter";
        };
        "[svg]" = {
          "editor.defaultFormatter" = "jock.svg";
        };

        # Other
        "telemetry.telemetryLevel" = "crash";
        "explorer.confirmDelete" = false;
        "explorer.confirmDragAndDrop" = false;
        "liveServer.settings.donotShowInfoMsg" = true;
        "liveshare.allowGuestDebugControl" = true;
        "liveshare.allowGuestTaskControl" = true;
        "liveshare.languages.allowGuestCommandControl" = true;
        "liveshare.notebooks.allowGuestExecuteCells" = true;
        "terminal.integrated.enableMultiLinePasteWarning" = "never";

        # Prettier
        "prettier.prettierPath" = "${pkgs.prettier}/lib/node_modules/prettier";
        "prettier.tabWidth" = 4;
        "prettier.trailingComma" = "all";
        "[css][github-actions-workflow][html][javascript][json][jsonc][markdown][scss][svelte][tailwindcss][typescript][typescriptreact][vue][yaml]" =
          {
            "editor.defaultFormatter" = "esbenp.prettier-vscode";
          };
        "[github-actions-workflow][yaml]" = {
          "prettier.tabWidth" = 2;
        };

        # Python
        "jupyter.askForKernelRestart" = false;
        "basedpyright.analysis.diagnosticMode" = "workspace";
        "basedpyright.analysis.typeCheckingMode" = "standard";
        "ruff.path" = [ "${pkgs.ruff}/bin/ruff" ];
        "[python]" = {
          "editor.defaultFormatter" = "charliermarsh.ruff";
        };

        # Web
        "caddyfile.executable" = "${pkgs.caddy}/bin/caddy";
        "emmet.excludeLanguages" = [ "markdown" ];
        "emmet.includeLanguages" = {
          "svelte" = "html";
        };
        "eslint.validate" = [
          "javascript"
          "javascriptreact"
          "typescript"
          "typescriptreact"
          "svelte"
        ];
        "javascript.inlayHints.functionLikeReturnTypes.enabled" = true;
        "javascript.inlayHints.parameterTypes.enabled" = true;
        "javascript.inlayHints.propertyDeclarationTypes.enabled" = true;
        "javascript.inlayHints.variableTypes.enabled" = true;
        "javascript.preferences.quoteStyle" = "double";
        "javascript.updateImportsOnFileMove.enabled" = "always";
        "svelte.ask-to-enable-ts-plugin" = false;
        "svelte.enable-ts-plugin" = true;
        "typescript.inlayHints.functionLikeReturnTypes.enabled" = true;
        "typescript.inlayHints.parameterTypes.enabled" = true;
        "typescript.inlayHints.propertyDeclarationTypes.enabled" = true;
        "typescript.inlayHints.variableTypes.enabled" = true;
        "typescript.preferences.quoteStyle" = "double";
        "typescript.updateImportsOnFileMove.enabled" = "always";
      };
    };
  };

  services.vscode-server.enable = true;
}
