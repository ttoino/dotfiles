{ config, ... }:
{
  services.caddy.environmentFile = config.age.secrets.caddy-env.path;

  age.secrets.caddy-env.rekeyFile = ./caddy_env.age;
}
