{
  services.slskd = {
    enable = true;
    group = "media";
    domain = null;

    settings = {
      shares.directories = [ ];
      directories = {
        incomplete = "/data/downloads/soulseek/incomplete";
        downloads = "/data/downloads/soulseek/complete";
      };
      transfers.download.destination.permissions.mode = "775";
    };
  };

  systemd.services.slskd.serviceConfig.UMask = "0002";

  ooo.proxy.virtualHosts.soulseek.upstream = "localhost:5030";
}
