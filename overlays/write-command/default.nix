{
  lib,
  runCommand,
  util-linux,
  writeShellApplication,
}:
{
  name,
  script,
  runtimeInputs ? [ ],
  bashOptions ? null,
  completions ? null,
}:
let
  application = writeShellApplication (
    {
      inherit name;
      runtimeInputs = runtimeInputs ++ [ util-linux ];
      text = lib.concatLines [
        "readonly program=${lib.escapeShellArg name}"
        (builtins.readFile ./cli.sh)
        (builtins.readFile script)
      ];
    }
    // lib.optionalAttrs (bashOptions != null) { inherit bashOptions; }
  );
in
if completions == null then
  application
else
  runCommand name { meta.mainProgram = name; } ''
    mkdir -p $out/bin
    ln -s ${lib.getExe application} $out/bin/${name}
    install -Dm644 ${completions}/_${name} \
      $out/share/zsh/site-functions/_${name}
    install -Dm644 ${completions}/${name}.bash \
      $out/share/bash-completion/completions/${name}
    install -Dm644 ${completions}/${name}.fish \
      $out/share/fish/vendor_completions.d/${name}.fish
  ''
