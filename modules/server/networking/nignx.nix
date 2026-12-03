{
  flake.modules.nixos.server_base = { lib, config, ... }:
    {
      options.services.nginx.virtualHosts = lib.mkOption {
        type = lib.types.attrsOf (lib.types.submodule {
          config.locations."= /robots.txt" = lib.mkDefault {
            extraConfig = ''
            access_log off;
            default_type text/plain;
            add_header Cache-Control "public, max-age=86400" always;
            return 200 "User-agent: *\nDisallow: /\n";
            '';
          };
        });
      };

      config = {
        # Open http and https ports
        networking.firewall.allowedTCPPorts = [
          80
          443
        ];
        networking.firewall.allowedUDPPorts = [
          80
          443
        ];

        services.nginx = {
          enable = true;
          recommendedGzipSettings = true;
          recommendedOptimisation = true;
          recommendedProxySettings = true;
          recommendedTlsSettings = true;

          # Block all other domains on wildcard 0.0.0.0
          virtualHosts."_" = {
            default = true;
            rejectSSL = true;
            locations."/" = { return = "444"; };
            locations."= /robots.txt" = lib.mkForce { return = "444"; };
          };

          # Block unmatched domains on VPN interfaces instead of falling back to the first vhost
          virtualHosts."_vpn" = {
            listenAddresses = [ "10.1.0.2" "10.2.0.1" "[fd00:11::2]" "[fd00:12::1]" ];
            default = true;
            rejectSSL = true;
            locations."/" = { return = "444"; };
            locations."= /robots.txt" = lib.mkForce { return = "444"; };
          };

          commonHttpConfig = ''
          proxy_headers_hash_max_size 1024;
          proxy_headers_hash_bucket_size 128;
          '';    

          appendHttpConfig = ''
          log_format vhost_combined '$host:$server_port $remote_addr - $remote_user [$time_local] '
                                '"$request" $status $body_bytes_sent '
                                '"$http_referer" "$http_user_agent"';

          access_log /var/log/nginx/access.log vhost_combined;
          '';
        };
      };
    };
}
