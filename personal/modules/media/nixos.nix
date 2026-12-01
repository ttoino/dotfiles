{
  config,
  lib,
  pkgs,
  ...
}:
{
  systemd.services.qbittorrent.serviceConfig.ExecStartPre = lib.mkAfter [
    (pkgs.writeShellScript "qbittorrent-set-webui-credentials" ''
      username=$(cat ${config.age.secrets.media-username.path})
      hash=$(cat ${config.age.secrets.qbittorrent-webui-password-hash.path})
      conf=/var/lib/qBittorrent/qBittorrent/config/qBittorrent.conf
      ${pkgs.gnused}/bin/sed -i '/^WebUI\\Username=/d' "$conf"
      ${pkgs.gnused}/bin/sed -i '/^WebUI\\Password_PBKDF2=/d' "$conf"
      printf 'WebUI\\Username=%s\n' "$username" >> "$conf"
      printf 'WebUI\\Password_PBKDF2=%s\n' "$hash" >> "$conf"
    '')
  ];

  services.slskd.environmentFile = config.age.secrets.slskd-env.path;

  age.secrets = {
    media-username = {
      rekeyFile = ./media_username.age;
      owner = "media";
      group = "media";
      mode = "0440";
    };
    media-password = {
      rekeyFile = ./media_password.age;
      owner = "media";
      group = "media";
      mode = "0440";
    };

    qbittorrent-webui-password-hash = {
      rekeyFile = ./qbittorrent_webui_password_hash.age;
      owner = config.services.qbittorrent.user;
      group = config.services.qbittorrent.group;
      generator = {
        script = "pbkdf2";
        dependencies = [ config.age.secrets.media-password ];
      };
    };

    slskd-api-key.rekeyFile = ./slskd_api_key.age;
    slskd-slsk-username.rekeyFile = ./slskd_slsk_username.age;
    slskd-slsk-password.rekeyFile = ./slskd_slsk_password.age;

    slskd-env = {
      rekeyFile = ./slskd_env.age;
      owner = config.services.slskd.user;
      group = config.services.slskd.group;
      generator = {
        script = "env";
        dependencies = with config.age.secrets; {
          inherit slskd-api-key slskd-slsk-username slskd-slsk-password;
          slskd-username = media-username;
          slskd-password = media-password;
        };
      };
    };
  };
}
