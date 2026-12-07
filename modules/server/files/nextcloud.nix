{
  my.secrets.server."nextcloud_admin_password" = { 
    bitwarden = { name = "NextCloud Admin"; field = "password"; };
    owner = "nextcloud";  
  };

  flake.modules.nixos.server = { pkgs, config, ... }: 
  let 
    cloud_domain = "cloud.stroby.org";
    default_borg_settings = import ../system/_borg_settings.nix { inherit config; };
  in {
    
    users.groups.notes.members = [ "nextcloud" "www-data" ];

    services.nextcloud = {
      enable = true;
      package = pkgs.nextcloud35;

      database.createLocally = true;
      configureRedis = true;
      maxUploadSize = "16G";

      autoUpdateApps.enable = true;
      extraAppsEnable = true;

      settings = {
        overwriteprotocol = "https";
        default_phone_region = "DE";
      };

      config = {
        dbtype = "pgsql";
        adminuser = "admin";
        adminpassFile = config.my.secrets."nextcloud_admin_password".path;
      };

      hostName = cloud_domain;
    };

    services.postgresql.ensureUsers = [ 
      { 
        name = "nextcloud";
        ensureDBOwnership = true;
      }
    ];

    services.redis.servers."nextcloud" = {
      bind = "127.0.0.1";
      openFirewall = false;
    };

    services.nginx.virtualHosts = {
      "${cloud_domain}" = {
        forceSSL = true;
        useACMEHost = config.my.domains.public;
        listenAddresses = [ "0.0.0.0" "10.1.0.2" "10.2.0.1" "[::]" "[fd00:11::2]" "[fd00:12::1]" ];
      };
    };

    systemd.services.borgbackup-job-fritz_behns_nextcloud = {
      vpnConfinement = {
        enable = true;
        vpnNamespace = "fritz";
      };
      onFailure = [ "unit-status@%n.service" ];
      requires = [ "fritz_behns_vpn_check.service" ];
      after = [ "fritz_behns_vpn_check.service" ];
    };

    services.borgbackup.jobs.fritz_behns_nextcloud = default_borg_settings // {
      group = "nextcloud";
      paths = "/var/lib/nextcloud";
      repo = "ssh://Stroby@192.168.178.39/volume1/BackUp/asus_server/nextcloud";
      startAt = "Sat 04:15";
      exclude = [ "*/.rnd" ];
      prune.keep = {
        last = 6;
      };
    };
  };
}
