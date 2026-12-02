{ inputs, packages, ... }:
[
  inputs.agenix-rekey.overlays.default
  inputs.nix4vscode.overlays.default
  inputs.shadows-plus-plus.overlays.default

  (final: prev: packages final)

  (final: prev: {
    sources = import ../_sources/generated.nix {
      inherit (final)
        fetchgit
        fetchurl
        fetchFromGitHub
        dockerTools
        ;
    };

    mopidy-local = prev.mopidy-local.overridePythonAttrs (oldAttrs: {
      inherit (final.sources.mopidy-local) version src;
    });

    mopidy-mpris = prev.mopidy-mpris.overridePythonAttrs (oldAttrs: {
      inherit (final.sources.mopidy-mpris) version src;

      dependencies = oldAttrs.dependencies ++ [ final.python3Packages.uritools ];
    });

    mcp-nixos = prev.mcp-nixos.override {
      python3Packages = prev.python3Packages.overrideScope (
        final: prev: {
          mcp = final.mcp_1;
        }
      );
    };

    lsd = prev.lsd.overrideAttrs (oldAttrs: {
      patches = (oldAttrs.patches or [ ]) ++ [ ../patches/lsd/skip-default-icons.patch ];
    });

    opencode = prev.opencode.overrideAttrs (oldAttrs: {
      patches = (oldAttrs.patches or [ ]) ++ [
        ../patches/opencode/no-ui-settings.patch
      ];
    });
  })
]
