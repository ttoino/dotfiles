{
  services.udiskie = {
    enable = true;
    automount = true;
    notify = true;
    # cake has no tray, and the default would wait for a tray.target
    tray = "never";
  };
}
