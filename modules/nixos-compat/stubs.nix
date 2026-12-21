{
  lib,
  options,
  ...
}:
let
  root = toString ../..;

  stubs = [
    [
      "programs"
      "nix-ld"
      "libraries"
    ]
    # GDM remembers the session each user last picked
    [
      "services"
      "displayManager"
      "defaultSession"
    ]
  ];

  # What the distribution already takes care of, ignored without a warning
  provided = [
    [
      "hardware"
      "enableAllFirmware"
    ]
    # The distribution's dynamic loader already runs binaries not built by Nix
    [
      "programs"
      "nix-ld"
      "enable"
    ]
    [
      "services"
      "displayManager"
      "gdm"
    ]
    # The distribution's fprintd comes with the vendors' drivers
    [
      "services"
      "fprintd"
    ]
    [
      "services"
      "gvfs"
    ]
    [
      "services"
      "pipewire"
    ]
    [
      "services"
      "printing"
    ]
    [
      "system"
      "stateVersion"
    ]
  ];

  # Options system-manager already stubs without a warning
  upstreamStubs = [ [ "boot" ] ];

  stubOption = lib.mkOption {
    type = lib.types.anything;
    visible = false;
    description = "Ignored on system-manager hosts, see modules/nixos-compat.";
  };

  warnIfDefined =
    path:
    let
      option = lib.attrByPath path { isDefined = false; } options;
      files = map (file: lib.removePrefix "${root}/" (toString file)) option.files;
    in
    lib.optional option.isDefined "nixos-compat: `${lib.showOption path}` is ignored on system-manager hosts (set in ${lib.concatStringsSep ", " files})";
in
{
  options = lib.foldl' lib.recursiveUpdate { } (
    map (path: lib.setAttrByPath path stubOption) (stubs ++ provided)
  );

  config.warnings = lib.concatMap warnIfDefined (stubs ++ upstreamStubs);
}
