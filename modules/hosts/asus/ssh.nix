{
  my.secrets.asus."asus_host_ssh_private_key" = {
    bitwarden = { name = "Asus Host"; field = "private_key"; };
    path = "/etc/ssh/ssh_host_ed25519_key";
    owner = "root";
    neededForUsers = true;
  };

  my.secrets.asus."asus_host_ssh_public_key" = {
    bitwarden = { name = "Asus Host"; field = "public_key"; };
    path = "/etc/ssh/ssh_host_ed25519_key.pub";
    owner = "root";
    neededForUsers = true;
  };

  my.secrets.asus."asus_host_rsa_ssh_private_key" = {
    bitwarden = { name = "Asus Host rsa"; field = "private_key"; };
    path = "/etc/ssh/ssh_host_rsa_key";
    owner = "root";
    neededForUsers = true;
  };

  my.secrets.asus."asus_host_rsa_ssh_public_key" = {
    bitwarden = { name = "Asus Host rsa"; field = "public_key"; };
    path = "/etc/ssh/ssh_host_rsa_key.pub";
    owner = "root";
    neededForUsers = true;
  };

   my.secrets.asus."asus_stroby_ssh_private_key" = {
    bitwarden = { name = "Asus"; field = "private_key"; };
    path = "/home/<username>/.ssh/id_ed25519";
    owner = "<username>";
  };

  my.secrets.asus."asus_stroby_ssh_key_public_key" = {
    bitwarden = { name = "Asus"; field = "public_key"; };
    path = "/home/<username>/.ssh/id_ed25519.pub";
    owner = "<username>";
  };

  
  flake.modules.nixos.core = { config, ... }: {
    users.users.${config.my.username}.openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMD0MCmI+FG2AjVjkWSY87OKM3NCdP9vBzobhAd8i8b stroby@nixos"
    ];
  };
}
