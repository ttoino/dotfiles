{
  inputs,
  lib,
  packages,
  patches,
  ...
}:
[
  inputs.agenix-rekey.overlays.default
  inputs.nix4vscode.overlays.default
  inputs.shadows-plus-plus.overlays.default

  (final: _prev: packages final)

  (final: prev: {
    sources = import ../_sources/generated.nix {
      inherit (final)
        fetchgit
        fetchurl
        fetchFromGitHub
        dockerTools
        ;
    };

    mopidy-local = prev.mopidy-local.overridePythonAttrs (_oldAttrs: {
      inherit (final.sources.mopidy-local) version src;
    });

    mopidy-mpris = prev.mopidy-mpris.overridePythonAttrs (oldAttrs: {
      inherit (final.sources.mopidy-mpris) version src;

      dependencies = oldAttrs.dependencies ++ [ final.python3Packages.uritools ];
    });
  })

  (
    _final: prev:
    lib.attrsets.mapAttrs (
      name: files:
      prev.${name}.overrideAttrs (oldAttrs: {
        patches = (oldAttrs.patches or [ ]) ++ files;
      })
    ) patches
  )
]
