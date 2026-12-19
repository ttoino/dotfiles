# userborn would rewrite the distribution's accounts, including the groups of
# existing users, so users and groups are only added, with systemd-sysusers
{
  config,
  lib,
  pkgs,
  ...
}:
let
  # Every distribution has root and nobody, which NixOS declares too
  users = lib.attrValues (
    removeAttrs config.users.users [
      "nobody"
      "root"
    ]
  );
  systemUsers = lib.filter (user: user.isSystemUser) users;
  members = lib.filter (user: user.isNormalUser || user.isSystemUser) users;

  groups = lib.subtractLists [ "root" ] (
    lib.unique (
      lib.concatMap (user: user.extraGroups) members
      ++ map (user: user.group) systemUsers
      ++ lib.mapAttrsToList (_name: wrapper: wrapper.group) (
        lib.filterAttrs (_name: wrapper: wrapper.enable) config.security.wrappers
      )
    )
  );

  home = user: if user.home == "/var/empty" then "-" else user.home;
  shell =
    user:
    if user.shell == null then
      "-"
    else if lib.isDerivation user.shell then
      "${user.shell}${user.shell.shellPath}"
    else
      toString user.shell;

  # IDs are left to sysusers, as NixOS's fixed IDs may be taken
  lines =
    map (group: "g ${group} -") groups
    ++ map (
      user: ''u ${user.name} -:${user.group} "${user.description}" ${home user} ${shell user}''
    ) systemUsers
    ++ lib.concatMap (user: map (group: "m ${user.name} ${group}") user.extraGroups) members;

  conf = pkgs.writeText "nixos-compat.conf" (lib.concatLines lines);
in
{
  services.userborn.enable = false;

  environment.etc."sysusers.d/nixos-compat.conf".source = conf;

  systemd = {
    # Modules order themselves around sysusers when it's on
    sysusers.enable = lib.mkForce true;

    # The distribution's systemd-sysusers.service only runs after an update of
    # /etc, so this runs on every activation that changes the file
    services.nixos-compat-sysusers = {
      description = "Create the users and groups of nixos-compat";
      wantedBy = [ "system-manager.target" ];
      before = [ "suid-sgid-wrappers.service" ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        # systemd-minimal, system-manager's systemd.package, leaves it out
        ExecStart = "${pkgs.systemd}/bin/systemd-sysusers ${conf}";
      };
    };
  };
}
