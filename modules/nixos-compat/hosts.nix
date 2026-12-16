# The distribution's /etc/hosts is replaced only while there are entries, and
# restored by system-manager once there are none
{
  config,
  host,
  lib,
  ...
}:
let
  cfg = config.networking.hosts;
in
{
  options.networking = {
    hostName = lib.mkOption {
      type = lib.types.str;
      default = host;
      description = "Written to /etc/hostname, which takes effect at the next boot.";
    };

    hosts = lib.mkOption {
      type = with lib.types; attrsOf (listOf str);
      default = { };
      description = "Extra hostnames for each address, added to /etc/hosts.";
    };
  };

  config.environment.etc = {
    hostname = {
      text = config.networking.hostName + "\n";
      replaceExisting = true;
    };

    hosts = lib.mkIf (cfg != { }) {
      replaceExisting = true;
      text = lib.concatLines (
        [
          "127.0.0.1 localhost"
          "127.0.1.1 ${config.networking.hostName}"
          "::1 ip6-localhost ip6-loopback"
          "fe00::0 ip6-localnet"
          "ff00::0 ip6-mcastprefix"
          "ff02::1 ip6-allnodes"
          "ff02::2 ip6-allrouters"
        ]
        ++ lib.mapAttrsToList (address: names: "${address} ${lib.concatStringsSep " " names}") (
          lib.filterAttrs (_address: names: names != [ ]) cfg
        )
      );
    };
  };
}
