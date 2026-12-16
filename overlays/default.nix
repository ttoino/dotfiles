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
  inputs.system-manager.overlays.default

  (final: _prev: packages final)

  (final: prev: {
    writeCommand = final.callPackage ./write-command { };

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

    shellcheck = prev.shellcheck.override {
      ShellCheck = prev.haskellPackages.ShellCheck.overrideAttrs (_oldAttrs: {
        src = final.fetchFromGitHub {
          owner = "adios-404";
          repo = "shellcheck";
          rev = "b80de75a740707fb1372b8078d14a8acbd7b00fc";
          hash = "sha256-6CnY9y40Fc+XJsKyIMa/TE/3JxcOctkHV7CErOpVkww=";
        };
      });
    };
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
