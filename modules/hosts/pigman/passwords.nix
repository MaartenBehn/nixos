{
  my.secrets.pigman."pigman_root_hashed_password" = {
    bitwarden = { name = "Pigman Login"; field = "hashed_password"; };
    owner = "root";
    neededForUsers = true;
  };

  my.secrets.pigman."pigman_stroby_hashed_password" = {
    bitwarden = { name = "Pigman Login"; field = "hashed_password"; };
    owner = "<username>";
    neededForUsers = true;
  };

  flake.modules.nixos.pigman = { config, ... }: {

    users.users.root.hashedPasswordFile = config.sops.secrets.pigman_root_hashed_password.path;
    users.users.${config.my.username}.hashedPasswordFile = config.sops.secrets.pigman_stroby_hashed_password.path;
  };
}
