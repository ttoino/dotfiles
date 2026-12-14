{ lib, ... }:
{
  ooo = {
    domain = "toino.pt";

    # The WireGuard network
    proxy.privateRanges = lib.mkBefore [ "10.0.0.0/24" ];
  };
}
