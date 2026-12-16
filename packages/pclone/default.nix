{
  writeShellApplication,
  runCommand,
  coreutils,
  gh,
  git,
  glab,
  jq,
}:
let
  script = writeShellApplication {
    name = "pclone";
    runtimeInputs = [
      coreutils
      gh
      git
      glab
      jq
    ];
    # Errors are handled by the script, so no errexit
    bashOptions = [
      "nounset"
      "pipefail"
    ];
    text = builtins.readFile ./pclone.sh;
  };
in
runCommand "pclone" { meta.mainProgram = "pclone"; } ''
  mkdir -p $out/bin
  ln -s ${script}/bin/pclone $out/bin/pclone
  install -Dm644 ${./completions/_pclone} $out/share/zsh/site-functions/_pclone
  install -Dm644 ${./completions/pclone.bash} $out/share/bash-completion/completions/pclone
  install -Dm644 ${./completions/pclone.fish} $out/share/fish/vendor_completions.d/pclone.fish
''
