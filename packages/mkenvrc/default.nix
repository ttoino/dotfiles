{
  writeShellApplication,
  direnv,
}:
writeShellApplication {
  name = "mkenvrc";
  runtimeInputs = [ direnv ];
  text = builtins.readFile ./mkenvrc.sh;
}
