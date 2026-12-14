{ username, ... }:
{
  users = {
    groups = {
      config = { };
    };

    users.${username} = {
      isNormalUser = true;
      extraGroups = [
        "config"
        "wheel"
      ];
    };
  };
}
