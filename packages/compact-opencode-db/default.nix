{
  writeCommand,
  coreutils,
  procps,
  sqlite,
}:
writeCommand {
  name = "compact-opencode-db";
  script = ./compact-opencode-db.sh;
  runtimeInputs = [
    coreutils
    procps
    sqlite
  ];
  completions = ./completions;
}
