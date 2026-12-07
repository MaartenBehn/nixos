{ config, ... }: let
  global_config = config;
in {
  flake.modules.nixos.asus = { config, lib, ... }: {
    services.dnsmasq = {
      enable = true;
      settings = {
        interface = [ "tunnel_wg" "local_wg" ];
        bind-interfaces = true;
        listen-address = [ "10.1.0.2" "10.2.0.1" "fd00:11::2" "fd00:12::1" ];

        domain-needed = true;
        bogus-priv = true;

        local = [ "/${config.domains.public}/" ];
        address = lib.flatten (map (domain: [ 
          "/${domain}/10.1.0.2" 
          "/${domain}/10.2.0.1" 
          "/${domain}/fd00:11::2" 
          "/${domain}/fd00:12::1" 
        ]) [ config.domains.public ]);
      };
    };
  };

  flake.modules.nixos.pigman = { config, lib, ... }: {
    services.dnsmasq = {
      enable = true;
      settings = let
        all_domains = lib.filter (d: d != null) [ config.domains.public config.domains.local ];
        asus_public = lib.filter (d: d != null) [ global_config.my.hosts.asus.domains.public ];
      in {
        interface = [ "local_wg" ];
        bind-interfaces = true;
        listen-address = [ "10.2.0.1" "fd00:12::1" ];

        domain-needed = true;
        bogus-priv = true;

        # Don't forward any of the local domains to upstream DNS
        local = lib.optional (config.domains.local != null) "/${config.domains.local}/";

        address = lib.flatten (map (domain: [ 
          "/.${domain}/10.2.0.1" 
          "/.${domain}/fd00:12::1" 
        ]) all_domains) 
        ++ lib.flatten (map (domain: [ 
          "/.${domain}/${global_config.my.hosts.asus.local_ip}" 
        ]) asus_public);
      };
    };
  };
}
