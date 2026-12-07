{
  /*
  flake.modules.nixos.server = { pkgs, ... }: {
    systemd.services.jackett = {
      vpnConfinement = {
        enable = true;
        vpnNamespace = "wg";
      };

      path = with pkgs; [
        curl
        jackett
      ];
      script = "
      curl curl ipinfo.io;
      jackett;
      ";
      wantedBy = [ "multi-user.target" ];
      serviceConfig.User = "stroby";
    };

    systemd.services.flaresolverr.vpnConfinement = {
      enable = true;
      vpnNamespace = "wg";
    };

    services.flaresolverr = {
      enable = true;
    };

    vpnNamespaces.mullvad = {
      portMappings = [
        { 
          from = 9117;
          to = 9117;
        }
        { 
          from = 8191;
          to = 8191;
        }
      ];
    };

    my.web_services = {
      "jackett" = {
        domains = "local";
        root = {
          proxyPass = "http://192.168.15.1:9117/"; 
        };
      };

      "flaresolverr" = {
        domains = "local";
        root = {
          proxyPass = "http://192.168.15.1:8191/"; 
        };
      };
    };
  };
  */
}
