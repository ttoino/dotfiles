{ config, lib, ... }:
let
  cfg = config.ooo;
in
{
  options.ooo = {
    domain = lib.mkOption {
      type = with lib.types; nullOr str;
      default = null;
      example = "example.com";
      description = ''
        The domain this user's services are reached at. Modules expose their
        services as subdomains of it, see ooo.proxy.virtualHosts.
      '';
    };

    proxy = {
      virtualHosts = lib.mkOption {
        type = lib.types.attrsOf (
          lib.types.submodule {
            options = {
              upstream = lib.mkOption {
                type = lib.types.str;
                example = "localhost:8080";
                description = "Address the requests are proxied to.";
              };

              private = lib.mkOption {
                type = lib.types.bool;
                default = true;
                description = "Only allow requests from ooo.proxy.privateRanges.";
              };

              proxyConfig = lib.mkOption {
                type = lib.types.lines;
                default = "";
                example = "header_up Host localhost";
                description = "Caddy configuration inside the reverse_proxy block.";
              };
            };
          }
        );
        default = { };
        description = ''
          Services proxied by Caddy at <name>.''${ooo.domain}, which also
          resolves to this host. Nothing is created when ooo.domain is null.
        '';
      };

      privateRanges = lib.mkOption {
        type = with lib.types; listOf str;
        description = "Client addresses allowed by private virtual hosts.";
      };
    };
  };

  config = lib.mkMerge [
    {
      # Not the default, so other layers can add to it
      ooo.proxy.privateRanges = [
        "192.168.0.0/16"
        "127.0.0.1"
        "::1"
      ];
    }

    (lib.mkIf (cfg.domain != null) {
      services.caddy.extraConfig =
        let
          ranges = lib.concatStringsSep " " cfg.proxy.privateRanges;
        in
        ''
          (private) {
            @not_private not remote_ip ${ranges}
            handle @not_private {
              respond "Forbidden" 403
            }
          }
        '';

      services.caddy.virtualHosts = lib.mapAttrs' (
        name: host:
        lib.nameValuePair "${name}.${cfg.domain}" {
          extraConfig =
            lib.optionalString host.private "import private\n"
            + "reverse_proxy * ${host.upstream}"
            + (
              if lib.trim host.proxyConfig == "" then
                "\n"
              else
                " {\n${
                   lib.concatMapStrings (line: if line == "" then "\n" else "  ${line}\n") (
                     lib.splitString "\n" (lib.trim host.proxyConfig)
                   )
                 }}\n"
            );
        }
      ) cfg.proxy.virtualHosts;

      networking.hosts."127.0.0.1" = map (name: "${name}.${cfg.domain}") (
        builtins.attrNames cfg.proxy.virtualHosts
      );
    })
  ];
}
