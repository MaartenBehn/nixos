{
  flake.modules.nixos.server_base = { config, lib, ... }: {
    options.server_ip = lib.mkOption {
      type = lib.types.string;
    };

    config.networking = {
      firewall.enable = true;
   
      networkmanager.enable = true;
      /*
      tempAddresses = "disabled";

      interfaces.enp3s0f3u1 = {
        macAddress = "02:11:22:33:44:55";
      };
      */
      
      networkmanager.dns = "none";
      useDHCP = false;
      dhcpcd.enable = false;
      dhcpcd.extraConfig = '' nohook resolv.conf '';
      nameservers = [ "1.1.1.1" "1.0.0.1" ];
    };

    # Only keep the mutable bits. /etc/NetworkManager itself also contains
    # nix-store symlinks, so preserve just the generated connection profiles.
    config.preservation.preserveAt."/persistent".directories = [
      {
        directory = "/etc/NetworkManager/system-connections";
        user = "root";
        group = "root";
        mode = "0700";
      }
      {
        directory = "/var/lib/NetworkManager";
        user = "root";
        group = "root";
        mode = "0755";
      }
      {
        directory = "/var/lib/dhparams";
        user = "root";
        group = "root";
        mode = "0755";
      }
      {
        directory = "/var/lib/nftables";
        user = "root";
        group = "root";
        mode = "0755";
      }
    ];
  };
}
