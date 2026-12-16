# Only the settings are written: the distribution's programs need the locales
# generated in its own locale-archive
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.i18n;
  timeZone = config.time.timeZone;

  locale = lib.concatLines (
    lib.mapAttrsToList (name: value: "${name}=${value}") (
      { LANG = cfg.defaultLocale; } // cfg.extraLocaleSettings
    )
  );
in
{
  options = {
    time.timeZone = lib.mkOption {
      type = with lib.types; nullOr str;
      default = null;
      example = "Europe/Lisbon";
      description = "The time zone, or null to keep the distribution's.";
    };

    i18n = {
      defaultLocale = lib.mkOption {
        type = with lib.types; nullOr str;
        default = null;
        example = "en_US.UTF-8";
        description = "LANG, or null to keep the distribution's locale.";
      };

      extraLocaleSettings = lib.mkOption {
        type = with lib.types; attrsOf str;
        default = { };
        example.LC_TIME = "en_GB.UTF-8";
        description = "LC_* variables, set along with LANG.";
      };
    };
  };

  config.environment.etc = lib.mkMerge [
    (lib.mkIf (timeZone != null) {
      localtime = {
        source = "${pkgs.tzdata}/share/zoneinfo/${timeZone}";
        replaceExisting = true;
      };

      # Debian's own record of the time zone
      timezone = {
        text = timeZone + "\n";
        replaceExisting = true;
      };
    })

    (lib.mkIf (cfg.defaultLocale != null) {
      "default/locale" = {
        text = locale;
        replaceExisting = true;
      };

      "locale.conf" = {
        text = locale;
        replaceExisting = true;
      };
    })
  ];
}
