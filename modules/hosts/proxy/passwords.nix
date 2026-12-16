{
  my.secrets.proxy."proxy_root_hashed_password" = {
    bitwarden = { name = "Proxy Login"; field = "hashed_password"; };
    owner = "root";
    neededForUsers = true;
  };

  flake.modules.nixos.proxy = { config, ... }: {
    users.users.root.hashedPasswordFile = config.sops.secrets.proxy_root_hashed_password.path;
  };
}
