{
  lib,

  hunspellDicts,
  neovim,
  runCommand,
  ...
}:
let
  dict = hunspellDicts.pt_PT;
in
runCommand "vim-spell-pt"
  {
    nativeBuildInputs = [ neovim ];

    meta = {
      description = "Portuguese spell file for Neovim";
      license = with lib.licenses; [
        gpl2
        lgpl21
        mpl11
      ];
    };
  }
  ''
    mkdir -p $out/spell
    cp ${dict}/share/hunspell/pt_PT.aff pt.aff
    cut -f1 ${dict}/share/hunspell/pt_PT.dic > pt.dic
    # Neovim exits with status 1 when HOME doesn't exist
    HOME=$(mktemp -d) nvim --headless --clean \
      --cmd 'mkspell $out/spell/pt.utf-8.spl ./pt' \
      -Es -n
    test -f $out/spell/pt.utf-8.spl
  ''
