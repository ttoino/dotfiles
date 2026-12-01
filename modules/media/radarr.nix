{
  services.radarr = {
    enable = true;
    group = "media";
  };

  ooo.proxy.virtualHosts.movies.upstream = "localhost:7878";
}
