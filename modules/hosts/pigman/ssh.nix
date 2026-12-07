{
  my.secrets.pigman."pigman_host_ssh_private_key" = {
    bitwarden = { name = "Pigman Host"; field = "private_key"; };
    path = "/etc/ssh/ssh_host_ed25519_key";
    owner = "root";
    neededForUsers = true;
  };

  my.secrets.pigman."pigman_host_ssh_public_key" = {
    bitwarden = { name = "Pigman Host"; field = "public_key"; };
    path = "/etc/ssh/ssh_host_ed25519_key.pub";
    owner = "root";
    neededForUsers = true;
  };

  my.secrets.pigman."pigman_host_rsa_ssh_private_key" = {
    bitwarden = { name = "Pigman Host rsa"; field = "private_key"; };
    path = "/etc/ssh/ssh_host_rsa_key";
    owner = "root";
    neededForUsers = true;
  };

  my.secrets.pigman."pigman_host_rsa_ssh_public_key" = {
    bitwarden = { name = "Pigman Host rsa"; field = "public_key"; };
    path = "/etc/ssh/ssh_host_rsa_key.pub";
    owner = "root";
    neededForUsers = true;
  };

  my.secrets.pigman."pigman_stroby_ssh_private_key" = {
    bitwarden = { name = "Pigman Stroby"; field = "private_key"; };
    path = "/home/<username>/.ssh/id_ed25519";
    owner = "<username>";
  };

  my.secrets.pigman."pigman_stroby_ssh_public_key" = {
    bitwarden = { name = "Pigman Stroby"; field = "public_key"; };
    path = "/home/<username>/.ssh/id_ed25519.pub";
    owner = "<username>";
  };

  flake.modules.nixos.core = { config, ... }: {
    users.users.${config.my.username}.openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGsrf+xBWKIdaKHDmXVXREFWCw7TNNzHgGgCdYYsI08i stroby@pigman"
    ];
  };

}
