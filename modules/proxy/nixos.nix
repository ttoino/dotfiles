{ pkgs, ... }:
{
  services.caddy = {
    enable = true;
    package = pkgs.caddy-cloudflare;
    globalConfig = "acme_dns cloudflare {env.CLOUDFLARE_API_TOKEN}";
  };

  networking.firewall.allowedTCPPorts = [
    80
    443
  ];
}
