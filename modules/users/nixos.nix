{ username, ... }:
{
  users.groups = {
    config = { };
  };

  users.users.${username} = {
    isNormalUser = true;
    extraGroups = [
      "config"
      "networkmanager"
      "wheel"
    ];
  };
}
