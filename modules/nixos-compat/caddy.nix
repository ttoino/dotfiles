{ nixosModulesPath, ... }:
{
  imports = [ "${nixosModulesPath}/services/web-servers/caddy" ];

  # The distribution owns /etc/passwd, so the caddy user can't be created
  systemd.services.caddy.serviceConfig.DynamicUser = true;
}
