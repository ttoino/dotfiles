{
  imports = [ ./common.nix ];

  networking.firewall.interfaces.wg0 = {
    allowedTCPPorts = [ 22000 ];
    allowedUDPPorts = [
      22000
      21027
    ];
  };

  ooo.proxy.virtualHosts.sync = {
    upstream = "localhost:8384";
    proxyConfig = "header_up Host localhost";
  };
}
