{
  services.bazarr = {
    enable = true;
    group = "media";
  };

  ooo.proxy.virtualHosts.captions.upstream = "localhost:6767";
}
