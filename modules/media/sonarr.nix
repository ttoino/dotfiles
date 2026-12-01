{
  services.sonarr = {
    enable = true;
    group = "media";
  };

  ooo.proxy.virtualHosts.shows.upstream = "localhost:8989";
}
