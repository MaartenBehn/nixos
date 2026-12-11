{
  my.secrets.server = { 
    immich_mail_pw = { 
      bitwarden = { name = "Immich"; field = "mail_password"; };
      owner = "maddy"; 
    };
  };
 

  flake.modules.nixos.server = { config, lib, pkgs, ... }: {
    services.maddy = {
      ensureAccounts = [
        "immich@${config.services.maddy.primaryDomain}"
      ];
      ensureCredentials = {
        "immich@${config.services.maddy.primaryDomain}".passwordFile = config.my.secrets.immich_mail_pw.path;
      };
    };

    services.postgresql.ensureUsers = [ 
      { 
        name = "immich";
        ensureDBOwnership = true;
      }
    ];

    environment.systemPackages = with pkgs; [
      immich-cli
    ]; 

    services.immich = {
      enable = true;
      port = 2283;
    };

    # immich actually runs in immich-server, not the "immich" wrapper unit.
    systemd.services.immich-server.serviceConfig.UMask = lib.mkForce "0027";

    # hardware acceleration 
    services.immich.accelerationDevices = null;
    users.users.immich.extraGroups = [ "video" "render" ];
    hardware.graphics.enable = true;

    my.web_services."immich" = {
      domains = "all";
      root = {
        proxyPass = "http://[::1]:${toString config.services.immich.port}";
        proxyWebsockets = true;
        recommendedProxySettings = true;
        extraConfig = ''
        client_max_body_size 50000M;
        proxy_read_timeout   600s;
        proxy_send_timeout   600s;
        send_timeout         600s;
        '';    
      };
    };

    services.redis.servers."immich" = {
      bind = "127.0.0.1";
      openFirewall = false;
    };

    my.backups.immich = {
      paths = [ "/var/lib/immich" ];
      group = "immich";
      repos.fritz_behns = {
        externalPath = "/volume1/BackUp/asus_server/immich";
        startAt = "Sat 04:00";
      };
    };
    preservation.preserveAt."/persistent".directories = [
      {
        directory = "/var/lib/immich";
        user = "immich";
        group = "immich";
        mode = "0750";
      }
      {
        directory = "/var/lib/redis-immich";
        user = "redis-immich";
        group = "redis-immich";
        mode = "0700";
      }
    ];
  };
}
