{ lib, ... }:
{
  options.ooo.opencode.passwordFile = lib.mkOption {
    type = with lib.types; nullOr str;
    default = null;
    example = "/run/user/1000/agenix/opencode-server-password";
    description = ''
      File with the password of the OpenCode service. When null, OpenCode
      generates one.
    '';
  };
}
