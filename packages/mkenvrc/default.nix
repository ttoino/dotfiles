{ writeCommand, direnv }:
writeCommand {
  name = "mkenvrc";
  script = ./mkenvrc.sh;
  runtimeInputs = [ direnv ];
  completions = ./completions;
}
