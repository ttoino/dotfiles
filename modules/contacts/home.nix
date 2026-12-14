{
  accounts.contact.basePath = "Contacts";

  programs = {
    khard.enable = true;
    vdirsyncer.enable = true;
  };
  services.vdirsyncer.enable = true;
}
