{
  flake.modules.nixos.core = { lib, config, ... }: {
    options = {
      
      my.web_services = lib.mkOption {
        type = lib.types.attrsOf (lib.types.submodule {
          options = {
            domains = lib.mkOption {
              type = lib.types.enum [ "local" "public" "all" ];
              description = "On local, public or all domains";
              default = "all";
            };
   
            root = lib.mkOption {
              type = lib.types.attrs;
              description = "Gets passed into services.nginx.virtualHosts.*.locations.\"/\"";
              default = {};
            };

            locations = lib.mkOption {
              type = lib.types.attrs;
              description = "To set other locations as services.nginx.virtualHosts.*.locations";
              default = {};
            };

            onDemand = lib.mkOption {
              type = lib.types.nullOr (lib.types.submodule {
                options = {
                  startUnits = lib.mkOption {
                    type = lib.types.listOf lib.types.str;
                    default = [ ];
                    description = "Systemd units to start when the wake socket is used.";
                  };

                  stopUnits = lib.mkOption {
                    type = lib.types.nullOr (lib.types.listOf lib.types.str);
                    default = null;
                    description = "Systemd units to stop once the proxy has been idle. Defaults to startUnits.";
                  };

                  backend = lib.mkOption {
                    type = lib.types.nullOr lib.types.str;
                    default = null;
                    description = ''
                      Backend passed to systemd-socket-proxyd. Either a UNIX
                      socket path or HOST:PORT. Defaults to root.proxyPass.
                    '';
                  };

                  idleTimeout = lib.mkOption {
                    type = lib.types.int;
                    default = 900;
                    description = "Seconds without connections before the proxy exits and the service is stopped.";
                  };

                  wakeTimeout = lib.mkOption {
                    type = lib.types.int;
                    default = 300;
                    description = "Maximum number of seconds to wait for the service to become ready.";
                  };

                  sshUsers = lib.mkOption {
                    type = lib.types.listOf lib.types.str;
                    default = [ ];
                    description = ''
                      Users for whom ~/.ssh/rc should wake this service before
                      their SSH command runs. Useful for services like GitLab.
                    '';
                  };
                };
              });
              default = null;
              description = ''
                When set, "/" is proxied through an on-demand wake socket
                instead of root.proxyPass, and a self-reloading page is served
                while the service starts. All other root settings (extraConfig,
                proxyWebsockets, ...) are kept.
              '';
            };
          };
        });
      };
    };

    config = let
      get_webservice = sub_domain: builtins.getAttr sub_domain config.my.web_services;

      get_domains = sub_domain:
        let svc = get_webservice sub_domain;
            loc = lib.optional (config.my.domains.local != null) config.my.domains.local;
            pub = lib.optional (config.my.domains.public != null) config.my.domains.public;
        in if svc.domains == "local"  then loc
        else if svc.domains == "public" then pub
        else (loc ++ pub);

      is_domain_local = domain: domain == config.my.domains.local;

      wake_socket = name: "http://unix:/run/on-demand/${name}.sock";

      on_demand_root = name: svc: {
        proxyPass = wake_socket name;
        extraConfig = (svc.root.extraConfig or "") + "\n" + ''
          proxy_read_timeout 2s;
          proxy_intercept_errors on;
          error_page 502 503 504 =200 @on_demand_${name};
        '';
      };

      on_demand_locations = name: {
        "~ ^/.+/((info/refs|git-upload-pack|git-receive-pack|git-upload-archive)$|info/lfs/)" = {
          proxyPass = wake_socket name;
          extraConfig = ''
            proxy_read_timeout 300s;
            proxy_send_timeout 300s;
            proxy_buffering off;
          '';
        };

        "@on_demand_${name}" = {
          extraConfig = ''
            default_type "text/html";
            add_header Retry-After 3 always;
            add_header Cache-Control "no-store" always;
            return 200 '<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta http-equiv="refresh" content="3"><title>Starting ${name}...</title><style>html,body{height:100%;margin:0}body{display:flex;align-items:center;justify-content:center;background:#0d1117;color:#e6edf3;font-family:system-ui,sans-serif}.box{text-align:center;max-width:32rem;padding:1rem}.spinner{width:48px;height:48px;margin:0 auto 24px;border:4px solid #30363d;border-top-color:#2f81f7;border-radius:50%;animation:s 1s linear infinite}@keyframes s{to{transform:rotate(360deg)}}p{opacity:.7;line-height:1.5}</style></head><body><div class="box"><div class="spinner"></div><h1>Starting ${name}...</h1><p>This page refreshes automatically and will show the service as soon as it is ready.</p></div></body></html>';
          '';
        };
      };

      make_vhost = sub_domain: domain:
        let svc = get_webservice sub_domain;
          local = is_domain_local domain;
          on_demand = svc.onDemand != null;
        in {
          name = "${sub_domain}.${domain}";
          value = {
            useACMEHost = lib.mkIf (config.my.domains.public != null) config.my.domains.public;
            forceSSL = config.my.domains.public != null;

            listenAddresses = [ "10.1.0.2" "10.2.0.1" "[fd00:11::2]" "[fd00:12::1]" ] ++ (if !local then [ "0.0.0.0" "[::]" ] else []);

            locations =
              lib.optionalAttrs on_demand (on_demand_locations sub_domain)
              // {
                "/" = if on_demand then (svc.root // on_demand_root sub_domain svc) else svc.root;
              }
              // svc.locations;
          };
        };
    in {
      services.nginx.virtualHosts = builtins.listToAttrs (
        lib.lists.flatten (
          builtins.map (sub_domain:
            builtins.map (make_vhost sub_domain) (get_domains sub_domain)
          ) (builtins.attrNames config.my.web_services)
        )
      );
    };
  };
}
