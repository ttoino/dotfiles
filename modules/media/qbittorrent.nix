{ pkgs, ... }:
{
  services.qbittorrent = {
    enable = true;
    group = "media";
    webuiPort = 6969;

    serverConfig = {
      Preferences = {
        Downloads = {
          SavePath = "/data/downloads/torrents";
        };
        Bittorrent = {
          QueueingMaxActiveDownloads = 10;
          QueueingMaxActiveTorrents = 10;
          QueueingMaxActiveUploads = 1;
          MaxConnecs = -1;
        };
        WebUI = {
          AlternativeUIEnabled = true;
          RootFolder = "${pkgs.vuetorrent}/share/vuetorrent";
        };
      };
    };
  };

  ooo.proxy.virtualHosts.torrents.upstream = "localhost:6969";
}
