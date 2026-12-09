{
  flake.modules.nixos.server = { config, lib, ... }: let
    default_borg_settings = import ../system/_borg_settings.nix { inherit config; };
  in {
    services.baikal = {
      enable = true;
      virtualHost = null;
    };

    systemd.services."phpfpm-${config.services.baikal.pool}".serviceConfig.StateDirectoryMode =
      lib.mkForce "0750";

    # Override the nginx config from:
    # https://github.com/NixOS/nixpkgs/blob/nixos-unstable/nixos/modules/services/web-apps/baikal.nix
    services.nginx.virtualHosts."baikal.${config.my.domains.public}" = {
      useACMEHost = config.my.domains.public;
      forceSSL = true;
      listenAddresses = [ "0.0.0.0" "10.1.0.2" "10.2.0.1" "[::]" "[fd00:11::2]" "[fd00:12::1]" ];
      root = "${config.services.baikal.package}/share/php/baikal/html";
      locations = {
        "/" = {
          index = "index.php";
        };
        "/.well-known/".extraConfig = ''
          rewrite ^/.well-known/caldav  /dav.php redirect;
          rewrite ^/.well-known/carddav /dav.php redirect;
        '';
        "~ /(\\.ht|Core|Specific|config)".extraConfig = ''
          deny all;
          return 404;
        '';
        "~ ^(.+\\.php)(.*)$".extraConfig = ''
          try_files $fastcgi_script_name =404;
          include                   ${config.services.nginx.package}/conf/fastcgi.conf;
          fastcgi_split_path_info   ^(.+\.php)(.*)$;
          fastcgi_pass              unix:${config.services.phpfpm.pools.${config.services.baikal.pool}.socket};
          fastcgi_param             SCRIPT_FILENAME  $document_root$fastcgi_script_name;
          fastcgi_param             PATH_INFO        $fastcgi_path_info;
        '';
      };

      serverAliases = [
        "www.baikal.${config.my.domains.public}"
      ];
    };

    services.borgbackup.jobs.fritz_behns_baikal = default_borg_settings // {
      group = "baikal";
      paths = "/var/lib/baikal";
      repo = "ssh://Stroby@192.168.178.39/volume1/BackUp/asus_server/baikal";
      startAt = "*-*-* 04:45";
    };

    services.borgbackup.jobs.proxy_baikal = default_borg_settings // {
      group = "baikal";
      paths = "/var/lib/baikal";
      repo = "ssh://root@10.0.0.1/backup/baikal";
      startAt = "*-*-* 04:50";
    };

    systemd.services.borgbackup-job-fritz_behns_baikal = {
      vpnConfinement = {
        enable = true;
        vpnNamespace = "fritz";
      };

      onFailure = [ "unit-status@%n.service" ];
      requires = [ "fritz_behns_vpn_check.service" ];
      after = [ "fritz_behns_vpn_check.service" ];
    };

    systemd.services.borgbackup-job-proxy_baikal.onFailure = [ "unit-status@%n.service" ];
  };
}
