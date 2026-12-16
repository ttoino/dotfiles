{
  writeCommand,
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
writeCommand {
  name = "update-projects";
  script = ./update-projects.sh;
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
  completions = ./completions;
}
