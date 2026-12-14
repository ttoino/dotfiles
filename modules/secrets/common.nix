{ lib, username, ... }:
{
  age = {
    rekey = {
      storageMode = "local";
      masterIdentities = lib.mkDefault [ "/home/${username}/.ssh/id_ed25519" ];
    };

    generators.env =
      { decrypt, deps, ... }:
      let
        envName = name: lib.toUpper (lib.replaceStrings [ "-" ] [ "_" ] name);
      in
      lib.concatStrings (
        lib.mapAttrsToList (name: dep: ''
          printf '%s="%s"\n' ${lib.escapeShellArg (envName name)} "$(${decrypt} ${lib.escapeShellArg dep.file} | tr -d '\n')"
        '') deps
      );

    generators.pbkdf2 =
      {
        pkgs,
        lib,
        decrypt,
        deps,
        ...
      }:
      let
        dep = lib.head deps;
      in
      "${lib.getExe pkgs.python3} ${./pbkdf2.py} < <(${decrypt} ${lib.escapeShellArg dep.file})";
  };
}
