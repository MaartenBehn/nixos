{
  flake.modules.nixos.server = {
    my.data_groups.media.writers = [ "whisparr" ];

    services.whisparr = { 
      enable = true;
      openFirewall = false;
    };

    systemd.services.whisparr.vpnConfinement = {
      enable = true;
      vpnNamespace = "mullvad";
    };

    vpnNamespaces.mullvad = {
      portMappings = [
        { 
          from = 6969;
          to = 6969;
        }
      ];
    };

    my.web_services."whisparr" = {
      domains = "local";
      root = {
        proxyPass = "http://192.168.15.1:6969/"; 
      };
    };
    preservation.preserveAt."/persistent".directories = [
      {
        directory = "/var/lib/whisparr";
        user = "whisparr";
        group = "whisparr";
        mode = "0700";
      }
    ];
  };
}
