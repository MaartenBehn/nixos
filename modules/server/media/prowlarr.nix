{
  flake.modules.nixos.server = {
    my.data_groups.media.writers = [ "prowlarr" ];

    services.prowlarr = { 
      enable = true;
      openFirewall = false;
    };

    systemd.services.prowlarr.vpnConfinement = {
      enable = true;
      vpnNamespace = "mullvad";
    };

    vpnNamespaces.mullvad = {
      portMappings = [
        { 
          from = 9696;
          to = 9696;
        }
      ];
    };

    my.web_services."prowlarr" = {
      domains = "local";
      root = {
        proxyPass = "http://192.168.15.1:9696/"; 
      };
    };
    # prowlarr runs with DynamicUser, so its StateDirectory lives under
    # /var/lib/private with a systemd-managed owner.
    preservation.preserveAt."/persistent".directories = [
      "/var/lib/private/prowlarr"
    ];
  };
}
