{
  flake.modules.nixos.server = {
    my.permissions.dataGroups.media.writers = [ "sonarr" ];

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
      "/var/lib/sonarr"
    ];
  };
}

