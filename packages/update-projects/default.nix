{
  writeShellApplication,
  runCommand,
  bash,
  coreutils,
  findutils,
  gawk,
  git,
  gnugrep,
  gnused,
  jq,
  pclone,
  rsync,
  util-linux,
}:
let
  script = writeShellApplication {
    name = "update-projects";
    # Not nix: the system's, which has the ooo registry entry
    runtimeInputs = [
      bash
      coreutils
      findutils
      gawk
      git
      gnugrep
      gnused
      jq
      pclone
      rsync
      util-linux
    ];
    # Errors are handled by the script, so no errexit
    bashOptions = [
      "nounset"
      "pipefail"
    ];
    text = builtins.readFile ./update-projects.sh;
  };
in
runCommand "update-projects" { meta.mainProgram = "update-projects"; } ''
  mkdir -p $out/bin
  ln -s ${script}/bin/update-projects $out/bin/update-projects
  install -Dm644 ${./completions/_update-projects} $out/share/zsh/site-functions/_update-projects
  install -Dm644 ${./completions/update-projects.bash} $out/share/bash-completion/completions/update-projects
  install -Dm644 ${./completions/update-projects.fish} $out/share/fish/vendor_completions.d/update-projects.fish
''
