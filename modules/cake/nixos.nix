{
  nix.settings = {
    substituters = [ "https://ags.cachix.org/" ];
    trusted-public-keys = [ "ags.cachix.org-1:naAvMrz0CuYqeyGNyLgE010iUiuf/qx6kYrUv3NwAJ8=" ];
    trusted-substituters = [ "https://ags.cachix.org/" ];
  };

  services = {
    # Needed to cache images
    gvfs.enable = true;

    # Power key is handled by cake
    logind.settings.Login.HandlePowerKey = "ignore";
  };
}
