{
  accounts.calendar.basePath = "Calendar";

  programs = {
    khal = {
      enable = true;

      locale = {
        dateformat = "%Y-%m-%d";
        longdateformat = "%Y-%m-%d";
        timeformat = "%H:%M:%S";
        datetimeformat = "%Y-%m-%dT%H:%M:%S";
        longdatetimeformat = "%Y-%m-%dT%H:%M:%S";
      };
    };

    vdirsyncer.enable = true;
  };
  services.vdirsyncer.enable = true;
}
