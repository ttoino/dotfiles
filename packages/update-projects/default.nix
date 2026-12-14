{
  writeShellApplication,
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
writeShellApplication {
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
}
