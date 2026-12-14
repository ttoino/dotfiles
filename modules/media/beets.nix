{ lib, pkgs, ... }:
let
  package = import ./beets-package.nix pkgs;
in
{
  users.users.beets = {
    isSystemUser = true;
    group = "media";
    home = "/var/lib/beets";
  };

  systemd = {
    services.beets = {
      description = "Beets Music Library Manager";
      after = [ "network.target" ];
      wantedBy = [ "multi-user.target" ];

      serviceConfig = {
        Type = "oneshot";
        User = "beets";
        Group = "media";
        UMask = "0002";
        ExecStartPre = "${package}/bin/beet import --quiet /data/media/music/untagged";
        ExecStart = "${package}/bin/beet update";
        ExecStartPost = "${package}/bin/beet fetchartist";
        TimeoutStartSec = "4h";
      };
    };

    timers.beets = {
      description = "Beets Music Library Manager";
      wantedBy = [ "timers.target" ];

      timerConfig = {
        OnCalendar = "00:00:00";
        Unit = "beets.service";
      };
    };
  };

  system.activationScripts.beets =
    let
      configFile = pkgs.writeText "beets-config.yaml" (
        lib.generators.toYAML { } {
          directory = "/data/media/music/tagged";

          plugins = [
            "embedart"
            "fetchart"
            "fetchartist"
            "lastgenre"
            "musicbrainz"
          ];

          import = {
            write = true;
            copy = true;
            resume = true;
            incremental = true;
            incremental_skip_later = true;
            from_scratch = false;
            log = "/var/lib/beets/log.log";
          };

          match = {
            max_rec = {
              album = "medium";
              artist = "medium";
              missing_tracks = "medium";
              unmatched_tracks = "medium";
            };
            preferred = {
              countries = [
                "XW"
                "US"
                "GB|UK"
                "KR"
              ];
              media = [ "Digital Media|File" ];
              original_year = true;
            };
            strong_rec_thresh = 0.4;
          };

          embedart = {
            remove_art_file = true;
          };

          fetchart = {
            enforce_ratio = true;
          };

          fetchartist = {
            filename = "cover";
          };

          lastgenre = {
            force = true;
          };
        }
      );

      setup = pkgs.writeShellApplication {
        name = "beets-setup";
        runtimeInputs = [ pkgs.coreutils ];
        text = builtins.readFile ./beets-setup.sh;
      };
    in
    "${lib.getExe setup} ${configFile}";
}
