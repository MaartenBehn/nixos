{
  flake.modules.nixos.server = {
    my.data_groups.media.writers = [ "radarr" ];

    services.radarr = { 
      enable = true;
      openFirewall = false;
    };

    systemd.services.radarr.vpnConfinement = {
      enable = true;
      vpnNamespace = "mullvad";
    };

    vpnNamespaces.mullvad = {
      portMappings = [
        { 
          from = 7878;
          to = 7878;
        }
      ];
    };

    my.web_services."radarr" = {
      domains = "local";
      root = {
        proxyPass = "http://192.168.15.1:7878/"; 
      };
    };
    preservation.preserveAt."/persistent".directories = [
      {
        directory = "/var/lib/radarr";
        user = "radarr";
        group = "radarr";
        mode = "0700";
      }
    ];
  };
}
