{
  flake.modules.nixos.core = { config , ...}: {
    networking.hostName = config.my.host;
  };

  flake.modules.nixos.networking = { config, ... }: {
    networking = {
      networkmanager.enable = true;
      nameservers = [
        "8.8.8.8"
        "8.8.4.4"
        "1.1.1.1"
        "208.67.222.222" # open DNS
        "208.67.220.220" # open DNS
      ];
      firewall = {
        enable = true;
      };
    };

    users.users."${config.my.username}" = {
      extraGroups = [
        "networkmanager"
      ];
    };

    services.gnome.gnome-keyring.enable = true;
    security.pam.services.login.enableGnomeKeyring = true;
    security.pam.services.hyprlock.enableGnomeKeyring = true;
  };
}
