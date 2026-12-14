# Units notify on failure with OnFailure = [ "notify-failure@%n.service" ]
{ pkgs, ... }:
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
  systemd.user.services."notify-failure@" = {
    Unit.Description = "Notify that %i failed";
    Service = {
      Type = "oneshot";
      ExecStart = "${notifyFailure}/bin/notify-failure %i";
    };
  };
}
