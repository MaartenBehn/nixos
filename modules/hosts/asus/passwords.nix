{
  my.secrets.asus."asus_stroby_hashed_password" = {
    bitwarden = { name = "Asus Login"; field = "hashed_password"; };
    owner = "<username>";
    neededForUsers = true;
  };

  my.secrets.asus."asus_root_hashed_password" = {
    bitwarden = { name = "Asus Login"; field = "hashed_password"; };
    owner = "root";
    neededForUsers = true;
  };

  flake.modules.nixos.asus = { config, ... }: {
    
    users.users.${config.my.username}.hashedPasswordFile = config.sops.secrets.asus_stroby_hashed_password.path;
    users.users.root.hashedPasswordFile = config.sops.secrets.asus_root_hashed_password.path;
  };
}
