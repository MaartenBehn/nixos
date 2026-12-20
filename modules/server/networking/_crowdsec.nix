{
  flake.modules.nixos.server = { config, lib, pkgs, ... }: { 

    services.crowdsec = {
      enable = true;
      autoUpdateService = true;

      hub = {
        collections = [
          "crowdsecurity/linux"
          "crowdsecurity/sshd"
          "crowdsecurity/nginx"
        ];
      };

      settings = {
        general = {
          api.server = {
            enable = true;
            listen_uri = "127.0.0.1:8086";
          };
        };
        lapi = {
          #  credentialsFile = "/var/lib/crowdsec/local_api_credentials.yaml";
        };
        capi = {
          #  credentialsFile = "/var/lib/crowdsec/online_api_credentials.yaml";
        };
      };

      localConfig = {
        acquisitions = [
          {
            source = "journalctl";
            journalctl_filter = [ "_SYSTEMD_UNIT=sshd.service" ];
            labels = { type = "syslog"; };
          }
          {
            source = "journalctl";
            journalctl_filter = [ "_SYSTEMD_UNIT=nginx.service" ];
            labels = { type = "nginx"; };
          }
        ];

        postOverflows = {
          s01Whitelist = [
            # Add trusted/VPN/local CIDR ranges here so admin/tunnel IPs are whitelisted
          ];
        };    
      };
    };

    my.web_services."crowdsec" = {
      domains = "local";
      root = {
        proxyPass = "http://127.0.0.1:8086/"; 
      };
    };
  };
}
