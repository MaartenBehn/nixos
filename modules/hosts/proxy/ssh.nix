{
  my.secrets.proxy."proxy_host_ssh_private_key" = {
    bitwarden = { name = "Proxy Host"; field = "private_key"; };
    path = "/etc/ssh/ssh_host_ed25519_key";
    owner = "root";
    neededForUsers = true;
  };

  my.secrets.proxy."proxy_host_ssh_public_key" = {
    bitwarden = { name = "Proxy Host"; field = "public_key"; };
    path = "/etc/ssh/ssh_host_ed25519_key.pub";
    owner = "root";
    neededForUsers = true;
  };

  my.secrets.proxy."proxy_host_rsa_ssh_private_key" = {
    bitwarden = { name = "Proxy Host rsa"; field = "private_key"; };
    path = "/etc/ssh/ssh_host_rsa_key";
    owner = "root";
    neededForUsers = true;
  };

  my.secrets.proxy."proxy_host_rsa_ssh_public_key" = {
    bitwarden = { name = "Proxy Host rsa"; field = "public_key"; };
    path = "/etc/ssh/ssh_host_rsa_key.pub";
    owner = "root";
    neededForUsers = true;
  };

  my.secrets.proxy."proxy_root_ssh_private_key" = {
    bitwarden = { name = "Proxy Root"; field = "private_key"; };
    path = "/root/.ssh/id_ed25519";
    owner = "root";
  };

  my.secrets.proxy."proxy_root_ssh_public_key" = {
    bitwarden = { name = "Proxy Root"; field = "public_key"; };
    path = "/root/.ssh/id_ed25519.pub";
    owner = "root";
  };

  flake.modules.nixos.core = { config, ... }: {
    users.users.${config.my.username}.openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIIfsyCjs8x9l3+nXW1VmyY5NKRPRzDTH3eK8GCdLeVIz root@proxy"
    ];
  };

}
