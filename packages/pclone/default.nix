{
  writeCommand,
  coreutils,
  gh,
  git,
  glab,
  jq,
}:
writeCommand {
  name = "pclone";
  script = ./pclone.sh;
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
  completions = ./completions;
}
