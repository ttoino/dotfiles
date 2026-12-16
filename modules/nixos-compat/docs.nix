# Only the outputs are added: man finds the pages through PATH
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.documentation;
in
{
  options.documentation = {
    enable = lib.mkEnableOption "documentation" // {
      default = true;
    };
    man.enable = lib.mkEnableOption "man pages" // {
      default = true;
    };
    info.enable = lib.mkEnableOption "info pages" // {
      default = true;
    };
    doc.enable = lib.mkEnableOption "documentation in /share/doc" // {
      default = true;
    };
    dev.enable = lib.mkEnableOption "documentation for developers";
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      (lib.mkIf cfg.man.enable {
        environment.extraOutputsToInstall = [ "man" ] ++ lib.optional cfg.dev.enable "devman";
      })

      (lib.mkIf cfg.info.enable {
        environment = {
          systemPackages = [ pkgs.texinfoInteractive ];
          extraOutputsToInstall = [ "info" ] ++ lib.optional cfg.dev.enable "devinfo";
          sessionVariables.INFOPATH = "/run/system-manager/sw/share/info:/usr/share/info";
          extraSetup = ''
            if [ -w $out/share/info ]; then
              shopt -s nullglob
              for i in $out/share/info/*.info $out/share/info/*.info.gz; do
                ${pkgs.buildPackages.texinfo}/bin/install-info $i $out/share/info/dir
              done
            fi
          '';
        };
      })

      (lib.mkIf cfg.doc.enable {
        environment.extraOutputsToInstall = [ "doc" ] ++ lib.optional cfg.dev.enable "devdoc";
      })
    ]
  );
}
