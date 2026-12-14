{
  writeShellApplication,
  coreutils,
  gh,
  git,
  glab,
  jq,
}:
writeShellApplication {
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
}
