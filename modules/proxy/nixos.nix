{
  config,
  lib,
  pkgs,
  ...
}:
{
  services.caddy = {
    enable = config.ooo.domain != null;
    package = pkgs.caddy-cloudflare;
    globalConfig = "acme_dns cloudflare {env.CLOUDFLARE_API_TOKEN}";
  };

  networking.firewall.allowedTCPPorts = lib.mkIf config.services.caddy.enable [
    80
    443
  ];
}
