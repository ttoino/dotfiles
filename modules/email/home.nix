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

  programs.aerc = {
    enable = true;

    extraConfig = {
      general.unsafe-accounts-conf = true;
      ui.mouse-enabled = true;
    };
  };

  # OAuth2 access token fetcher, used by aerc's outgoing-cred-cmd
  xdg.configFile."email/oauth-token.py".text = ''
    import json
    import os
    import sys
    import urllib.parse
    import urllib.request

    if len(sys.argv) != 5:
        sys.exit("usage: oauth-token.py <token-url> <client-id-file> <client-secret-file> <refresh-token-file>")


    def read(path):
        with open(os.path.expanduser(os.path.expandvars(path))) as f:
            return f.read().strip()


    data = urllib.parse.urlencode(
        {
            "grant_type": "refresh_token",
            "client_id": read(sys.argv[2]),
            "client_secret": read(sys.argv[3]),
            "refresh_token": read(sys.argv[4]),
        }
    ).encode()

    with urllib.request.urlopen(sys.argv[1], data) as response:
        print(json.load(response)["access_token"])
  '';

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
