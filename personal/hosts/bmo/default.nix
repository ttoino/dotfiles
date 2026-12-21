{ modules, traits, ... }:
{
  username = "toino";
  kind = "system-manager";

  traits = with traits; [
    base
  ];

  modules = with modules; [
    network-manager
    ssh
  ];
}
