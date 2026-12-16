{
  writeShellApplication,
  runCommand,
  direnv,
}:
let
  script = writeShellApplication {
    name = "mkenvrc";
    runtimeInputs = [ direnv ];
    text = builtins.readFile ./mkenvrc.sh;
  };
in
runCommand "mkenvrc" { meta.mainProgram = "mkenvrc"; } ''
  mkdir -p $out/bin
  ln -s ${script}/bin/mkenvrc $out/bin/mkenvrc
  install -Dm644 ${./completions/_mkenvrc} $out/share/zsh/site-functions/_mkenvrc
  install -Dm644 ${./completions/mkenvrc.bash} $out/share/bash-completion/completions/mkenvrc
  install -Dm644 ${./completions/mkenvrc.fish} $out/share/fish/vendor_completions.d/mkenvrc.fish
''
