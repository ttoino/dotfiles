{
  services.lidarr = {
    enable = true;
    group = "media";
  };

  ooo.proxy.virtualHosts.music.upstream = "localhost:8686";
}
