{ config, ... }: let
  global_config = config;
in {
  my.secrets.networking_vpn = {
    "wireguard_private_laptop_private_key" = { 
      bitwarden = { name = "Wireguard Private Laptop"; field = "private_key";  };
      owner = "<username>";
    };
    "wireguard_private_local_laptop_private_key" = { 
      bitwarden = { name = "Wireguard Private Local Laptop"; field = "private_key";  };
      owner = "<username>";
    };
    "wireguard_fritz_behns_stroby_laptop_private_key" = { 
      bitwarden = { name = "Wireguard Fritz Behns Stroby Laptop"; field = "private_key";  };
      owner = "<username>";
    };
    "wireguard_fritz_behns_stroby_laptop_preshared_key" = { 
      bitwarden = { name = "Wireguard Fritz Behns Stroby Laptop"; field = "preshared_key";  };
      owner = "<username>";
    };
  };

  flake.modules.nixos.networking_vpn = { config, lib, pkgs, ... }: {
     
    networking.wg-quick.interfaces = {
      private = {  
        privateKeyFile = config.my.secrets."wireguard_private_laptop_private_key".path;
        address = [ "10.1.0.3/24" "fd00:11::3/64" ];
        dns = [ "10.1.0.2" "fd00:11::2" ];

        peers = [
          {
            # proxy
            publicKey = "y/Up4Ps6jIdZHzOL2LDYnkZB3JL03MZtZmGLZXESr1U=";
            endpoint = "138.199.203.38:51821";
            allowedIPs = [ "10.1.0.0/24" "fd00:11::/64" ]; 
            persistentKeepalive = 25;
          }
        ];
        autostart = false;
      };

      private_local = {  
        privateKeyFile = config.my.secrets."wireguard_private_local_laptop_private_key".path;
        address = [ "10.2.0.2/24" "fd00:12::2/64" ];
        dns = [ "10.2.0.1" "fd00:12::1" ];

        peers = [
          {
            # asus
            publicKey = "nX/bkTRB30KdpeDsKlw9ZjQhVSd7hGLzbnVM9exwyF4=";
            endpoint = "${global_config.my.hosts."asus".local_ip}:51823";
            allowedIPs = [ "10.2.0.0/24" "fd00:12::/64" ];
            persistentKeepalive = 25;
          }
        ];
        autostart = false;
      };

      fritz_behns = {  
        privateKeyFile = config.my.secrets."wireguard_fritz_behns_stroby_laptop_private_key".path;
        address = [ "192.168.178.201/24" ];
        listenPort = 51820;
        dns = [ "192.168.178.1" "fritz.box" ];

        peers = [
          {
            publicKey = "mrcEyPu/E0HKqmpazQRj7baIKHnqAKic4SuT6DI59BQ=";
            presharedKeyFile = config.my.secrets."wireguard_fritz_behns_stroby_laptop_preshared_key".path;
            endpoint = "u73237za9dqn7w2w.myfritz.net:53021";
            allowedIPs = [ "192.168.178.0/24" "0.0.0.0/0" ];
            persistentKeepalive = 25;
          }
        ];
        autostart = false;
      };

      pigman = {  
        privateKeyFile = config.my.secrets."wireguard_private_local_laptop_private_key".path;
        address = [ "10.2.0.2/24" "fd00:12::2/64" ];
        dns = [ "10.2.0.1" "fd00:12::1" ];

        peers = [
          {
            # asus
            publicKey = "nX/bkTRB30KdpeDsKlw9ZjQhVSd7hGLzbnVM9exwyF4=";
            endpoint = "${global_config.my.hosts."pigman".local_ip}:51823";
            allowedIPs = [ "10.1.0.0/24" "10.2.0.0/24" "fd00:11::/64" "fd00:12::/64" ];
            persistentKeepalive = 25;
          }
        ];
        autostart = false;
      };
    };

    environment.systemPackages = map (name:
      pkgs.writeScriptBin "${name}_vpn" #fish
      ''
        #!${pkgs.fish}/bin/fish
        set SERVICE "wg-quick-${name}.service"

        if systemctl is-active --quiet "$SERVICE"
          echo "Stopping wg-quick interface: ${name}..."
          sudo systemctl stop "$SERVICE"
        else
          echo "Starting wg-quick interface: ${name}..."
          sudo systemctl start "$SERVICE"
        end
      ''
    ) (builtins.attrNames config.networking.wg-quick.interfaces); 

    # Allow user to stop and start vpns without sudo
    security.sudo.extraRules = [
      {
        users = [ config.my.username ];        
        commands = [
          {
            command = "/run/current-system/sw/bin/systemctl start wg-quick-*";
            options = [ "NOPASSWD" ];
          }
          {
            command = "/run/current-system/sw/bin/systemctl stop wg-quick-*";
            options = [ "NOPASSWD" ];
          }
          {
            command = "/run/current-system/sw/bin/systemctl restart wg-quick-*";
            options = [ "NOPASSWD" ];
          }
        ];      
      }
    ];
  };
}
