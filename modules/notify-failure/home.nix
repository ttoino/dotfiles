{ lib, pkgs, ... }:
let
  notifyFailure = pkgs.writeShellApplication {
    name = "notify-failure";
    runtimeInputs = with pkgs; [
      libnotify
      systemd
    ];
    text = builtins.readFile ./notify-failure.sh;
  };
in
{
  # Adds a default to every user service, so the module system merges it into
  # Home Manager's own service type
  options.systemd.user.services = lib.mkOption {
    type = lib.types.attrsOf (
      lib.types.submodule (
        { name, ... }:
        {
          config.Unit.OnFailure = lib.mkIf (name != "notify-failure@") (
            lib.mkDefault [ "notify-failure@%n.service" ]
          );
        }
      )
    );
  };

  config.systemd.user.services."notify-failure@" = {
    Unit.Description = "Notify that %i failed";
    Service = {
      Type = "oneshot";
      ExecStart = "${notifyFailure}/bin/notify-failure %i";
    };
  };
}
