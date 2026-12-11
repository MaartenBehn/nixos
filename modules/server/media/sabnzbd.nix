{
  flake.modules.nixos.server = { pkgs, config, ... }: {
    my.data_groups.media.writers = [ "sabnzbd" ];

    services.sabnzbd = {
      enable = true;
      configFile = null;
      
      settings = {
        misc = {
          host = "0.0.0.0";
          port = 7979;
          host_whitelist = "sabnzbd.${config.my.domains.local}";
        }; 
      };
    };

    systemd.services.sabnzbd = {
      vpnConfinement = {
        enable = true;
        vpnNamespace = "mullvad";
      };
    };

    vpnNamespaces.mullvad = {
      portMappings = [
        { 
          from = 7979;
          to = 7979;
        }
      ];
    };

    my.web_services."sabnzbd" = {
      domains = "local";
      root = {
        proxyPass = "http://192.168.15.1:7979/"; 
      };
    };

    preservation.preserveAt."/persistent".directories = [
      {
        directory = "/var/lib/sabnzbd";
        user = "sabnzbd";
        group = "sabnzbd";
        mode = "0700";
      }
    ];
  }; 
}
