{ pkgs, username, ... }:
{
  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
      AllowUsers = [ username ];
    };
  };

  environment.systemPackages = with pkgs; [ waypipe ];

  networking.firewall.allowedTCPPorts = [ 22 ];
}
