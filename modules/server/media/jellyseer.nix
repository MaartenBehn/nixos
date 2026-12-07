{
  flake.modules.nixos.server = {
    services.jellyseerr = {
      enable = true;
      port = 5055;
    };

    /*
    systemd.services.jellyseerr.vpnConfinement = {
      enable = true;
      vpnNamespace = "mullvad";
    };

    vpnNamespaces.mullvad = {
      portMappings = [
        { 
          from = 5055;
          to = 5055;
        }
      ];
    };
    */

    my.web_services."seerr" = {
      domains = "local";
      root = {
        proxyPass = "http://127.0.0.1:5055/"; 
      };
    };
  };
}
