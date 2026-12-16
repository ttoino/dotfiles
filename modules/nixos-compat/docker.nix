# The package and the docker group come from the distribution, so only its
# settings are translated
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.virtualisation.docker;
  onBoot = if cfg.enableOnBoot then "Enable" else "Disable";
in
{
  options.virtualisation.docker = {
    enable = lib.mkEnableOption "the distribution's Docker daemon settings";

    enableOnBoot = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether docker.service starts on boot, instead of on the first use of its socket.";
    };

    storageDriver = lib.mkOption {
      type = with lib.types; nullOr str;
      default = null;
      description = "The storage driver, or null to keep the distribution's default.";
    };

    daemon.settings = lib.mkOption {
      inherit (pkgs.formats.json { }) type;
      default = { };
      description = "Written to /etc/docker/daemon.json.";
    };

    autoPrune = {
      enable = lib.mkEnableOption "periodically pruning Docker resources";

      flags = lib.mkOption {
        type = with lib.types; listOf str;
        default = [ ];
        example = [ "--all" ];
      };

      dates = lib.mkOption {
        type = with lib.types; either str (listOf str);
        default = "weekly";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    virtualisation.docker.daemon.settings.storage-driver = lib.mkIf (
      cfg.storageDriver != null
    ) cfg.storageDriver;

    environment.etc."docker/daemon.json" = lib.mkIf (cfg.daemon.settings != { }) {
      text = builtins.toJSON cfg.daemon.settings;
      replaceExisting = true;
    };

    systemd.services = {
      docker-prune = lib.mkIf cfg.autoPrune.enable {
        description = "Prune docker resources";
        after = [ "docker.service" ];
        requires = [ "docker.service" ];
        serviceConfig.Type = "oneshot";
        script = "/usr/bin/docker system prune -f ${lib.escapeShellArgs cfg.autoPrune.flags}";
        startAt = cfg.autoPrune.dates;
      };

      # The distribution enables docker.service itself, and a drop-in can't
      # take it out of multi-user.target
      docker-enable-on-boot = {
        description = "${onBoot} docker.service on boot";
        wantedBy = [ "system-manager.target" ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          ExecStart = "-${config.systemd.package}/bin/systemctl ${lib.toLower onBoot} docker.service";
        };
      };
    };
  };
}
