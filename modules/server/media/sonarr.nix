{
  flake.modules.nixos.server = {
    my.data_groups.media.writers = [ "sonarr" ];

    services.sonarr = { 
      enable = true;
      openFirewall = false;
    };

    systemd.services.sonarr.vpnConfinement = {
      enable = true;
      vpnNamespace = "mullvad";
    };

    vpnNamespaces.mullvad = {
      portMappings = [
        { 
          from = 8989;
          to = 8989;
        }
      ];
    };

    my.web_services."sonarr" = {
      domains = "local";
      root = {
        proxyPass = "http://192.168.15.1:8989/"; 
      };
    };
    preservation.preserveAt."/persistent".directories = [
      {
        directory = "/var/lib/sonarr";
        user = "sonarr";
        group = "sonarr";
        mode = "0700";
      }
    ];
  };
}

