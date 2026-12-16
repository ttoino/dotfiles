# system-manager would replace the distribution's /etc/sudoers, so the rules
# go to sudoers.d, for the distribution's sudo
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.security.sudo;

  toUserString = user: if lib.isInt user then "#${toString user}" else user;
  toGroupString = group: if lib.isInt group then "%#${toString group}" else "%${group}";
  toCommandString =
    command:
    if lib.isString command then
      command
    else
      lib.concatMapStrings (option: "${option}:") command.options
      + lib.optionalString (command.options != [ ]) " "
      + command.command;

  toRuleLines =
    rule:
    map (
      who:
      "${who} ${rule.host}=(${rule.runAs}) ${lib.concatMapStringsSep ", " toCommandString rule.commands}"
    ) (map toUserString rule.users ++ map toGroupString rule.groups);

  # system-manager adds the include for the /etc/sudoers it would write, and
  # this file is already in sudoers.d
  extraConfig = lib.replaceStrings [ "@includedir /etc/sudoers.d\n" ] [ "" ] cfg.extraConfig;

  unchecked = pkgs.writeText "nixos-compat-sudoers" (
    lib.concatLines (lib.concatMap toRuleLines cfg.extraRules) + extraConfig
  );

  sudoers = pkgs.runCommand "nixos-compat-sudoers" { nativeBuildInputs = [ pkgs.sudo ]; } ''
    visudo -cqf ${unchecked}
    cp ${unchecked} $out
  '';

  unsupported = lib.types.submodule {
    options = {
      enable = lib.mkEnableOption "it, which system-manager hosts don't support";
      extraRules = lib.mkOption {
        type = lib.types.raw;
        default = [ ];
        description = "Ignored on system-manager hosts.";
      };
    };
  };
in
{
  # NixOS modules write rules for every implementation, btrbk for instance
  options.security = {
    sudo-rs = lib.mkOption {
      type = unsupported;
      default = { };
    };
    doas = lib.mkOption {
      type = unsupported;
      default = { };
    };
  };

  config = lib.mkMerge [
    # As on NixOS, now that it leaves /etc/sudoers alone
    { security.sudo.enable = lib.mkOverride 900 true; }

    (lib.mkIf cfg.enable {
      environment.etc = {
        sudoers.enable = lib.mkForce false;

        "sudoers.d/nixos-compat" = lib.mkIf (cfg.extraRules != [ ] || extraConfig != "") {
          source = sudoers;
          mode = "0440";
        };
      };
    })

    {
      assertions =
        map
          (name: {
            assertion = !config.security.${name}.enable;
            message = "nixos-compat: security.${name} isn't supported on system-manager hosts, use security.sudo";
          })
          [
            "sudo-rs"
            "doas"
          ];
    }
  ];
}
