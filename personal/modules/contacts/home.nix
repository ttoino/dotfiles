{ config, ... }:
{
  accounts.contact.accounts.personal_gmail = {
    remote.type = "google_contacts";

    local = {
      type = "filesystem";
      fileExt = ".vcf";
    };

    vdirsyncer = {
      enable = true;
      collections = [ "from a" ];

      tokenFile = "~/.config/vdirsyncer/google_contacts_token";
      clientIdCommand = [
        "sh"
        "-c"
        "cat ${config.age.secrets.contacts-google-client-id.path}"
      ];
      clientSecretCommand = [
        "sh"
        "-c"
        "cat ${config.age.secrets.contacts-google-client-secret.path}"
      ];
    };

    khard = {
      enable = true;
      defaultCollection = "default";
    };
  };

  age.secrets = {
    contacts-google-client-id.rekeyFile = ./google_client_id.age;
    contacts-google-client-secret.rekeyFile = ./google_client_secret.age;
  };
}
