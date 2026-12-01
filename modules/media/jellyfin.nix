{
  services.jellyfin = {
    enable = true;
    group = "media";
  };

  # Hardware acceleration
  hardware.graphics.enable = true;

  ooo.proxy.virtualHosts.watch.upstream = "localhost:8096";
}
