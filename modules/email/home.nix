{ config, ... }:
{
  accounts.email.maildirBasePath = "Email";

  programs.offlineimap = {
    enable = true;

    pythonFile = ''
      import os

      def get_secret(path):
          with open(os.path.expandvars(path)) as f:
              return f.read().strip()
    '';
  };

  systemd.user = {
    services.offlineimap = {
      Unit = {
        Description = "offlineimap email synchronization";
        After = [ "network-online.target" ];
        Wants = [ "network-online.target" ];
      };

      Service = {
        Type = "oneshot";
        ExecStart = "${config.programs.offlineimap.package}/bin/offlineimap";
      };
    };

    timers.offlineimap = {
      Unit = {
        Description = "offlineimap email synchronization";
      };

      Timer = {
        OnCalendar = "*:0/5";
        Unit = "offlineimap.service";
      };

      Install = {
        WantedBy = [ "timers.target" ];
      };
    };
  };
}
