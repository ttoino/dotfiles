{ config, ... }:
{
  accounts.email.maildirBasePath = "Email";

  programs = {
    offlineimap = {
      enable = true;

      pythonFile = builtins.readFile ./offlineimap.py;
    };

    aerc = {
      enable = true;

      extraConfig = {
        general.unsafe-accounts-conf = true;
        ui.mouse-enabled = true;
      };
    };
  };

  # OAuth2 access token fetcher, used by aerc's outgoing-cred-cmd
  xdg.configFile."email/oauth-token.py".source = ./oauth-token.py;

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
