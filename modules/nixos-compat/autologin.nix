# The distribution's GDM and agetty are configured, with its own PAM and login
{
  config,
  lib,
  pkgs,
  ...
}:
let
  autoLogin = config.services.displayManager.autoLogin;
  getty = config.services.getty;

  autologinOnce = pkgs.writeCommand {
    name = "nixos-compat-autologin";
    runtimeInputs = [ pkgs.coreutils ];
    script = ./autologin.sh;
  };

  gettyStart =
    if getty.autologinOnce then
      "${lib.getExe autologinOnce} %I ${getty.autologinUser}"
    else
      "/sbin/agetty --autologin ${getty.autologinUser} --noclear - $TERM";
in
{
  options.services = {
    displayManager.autoLogin = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = autoLogin.user != null;
        defaultText = lib.literalExpression "config.services.displayManager.autoLogin.user != null";
        description = "Whether GDM logs a user in automatically.";
      };

      user = lib.mkOption {
        type = with lib.types; nullOr str;
        default = null;
        description = "The user GDM logs in automatically.";
      };
    };

    getty = {
      autologinUser = lib.mkOption {
        type = with lib.types; nullOr str;
        default = null;
        description = "The user logged in automatically on the virtual consoles.";
      };

      autologinOnce = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Log the user in on tty1 only, once per boot.";
      };
    };
  };

  config.environment.etc = {
    # GDM has no drop-in directory. Debian's path, which Ubuntu shares
    "gdm3/custom.conf" =
      lib.mkIf
        (autoLogin.enable && autoLogin.user != null && config.services.displayManager.gdm.enable or false)
        {
          text = lib.generators.toINI { } {
            daemon = {
              AutomaticLoginEnable = true;
              AutomaticLogin = autoLogin.user;
            };
          };
          replaceExisting = true;
        };

    "systemd/system/getty@.service.d/50-nixos-compat.conf" = lib.mkIf (getty.autologinUser != null) {
      text = ''
        [Service]
        ExecStart=
        ExecStart=-${gettyStart}
      '';
    };
  };
}
