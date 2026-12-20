{
  flake.modules.nixos.core = { lib, config, pkgs, ... }: {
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

            on_demand = lib.mkOption {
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

                  showLoadingPage = lib.mkOption {
                    type = lib.types.bool;
                    default = true;
                    description = ''
                      Show the self-reloading start page while the service wakes.
                      Disable for services that load on their own (e.g. a static
                      SPA) so requests are not intercepted.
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

                  title = lib.mkOption {
                    type = lib.types.nullOr lib.types.str;
                    default = null;
                    description = "Title shown on the startup page. Defaults to the service name.";
                  };

                  description = lib.mkOption {
                    type = lib.types.nullOr lib.types.str;
                    default = null;
                    description = "Subtitle shown on the startup page.";
                  };

                  accent = lib.mkOption {
                    type = lib.types.str;
                    default = "#2f81f7";
                    description = "Accent colour (CSS colour) used by the startup page.";
                  };

                  check = lib.mkOption {
                    type = lib.types.nullOr lib.types.package;
                    default = null;
                    description = ''
                      Package containing an executable readiness check. It is run
                      repeatedly until it exits 0 or wakeTimeout expires. The main
                      program defaults to the package name; set meta.mainProgram
                      if it differs.
                    '';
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
                while the service starts.                 All other root settings (extraConfig,
                proxyWebsockets, ...) are kept.
              '';
            };

            auth = lib.mkOption {
              type = lib.types.enum [ "none" "authelia" ];
              default = "none";
              description = ''
                "authelia" puts the vhost behind Authelia forward-auth.
                Every location inherits the check unless overridden via authBypass.
              '';
            };

            authBypass = lib.mkOption {
              type = lib.types.attrsOf lib.types.attrs;
              default = { };
              description = ''
                Locations that bypass Authelia authentication. Keys use the same
                naming as locations. If a location with the same name already
                exists it is extended, otherwise the entry must be a complete
                location definition (e.g. with proxyPass).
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

      # A location that serves content itself (static files or a redirect) must
      # not be turned into a wake-socket proxy.
      served_directly = location:
        (location.root or null) != null
        || (location.alias or null) != null
        || (location.return or null) != null;

      on_demand_root = name: svc: {
        proxyPass = wake_socket name;
        extraConfig = (svc.root.extraConfig or "") + "\n" + ''
          proxy_read_timeout 1s;
          proxy_intercept_errors on;
        '' + lib.optionalString svc.on_demand.showLoadingPage ''
          error_page 502 503 504 =200 @on_demand_${name};
        '';
      };

      on_demand_proxied_locations = name: svc:
        lib.mapAttrs
          (_: location:
            if served_directly location then location
            else location // { proxyPass = wake_socket name; }
          )
          svc.locations;

      prettyName = name:
        let
          n = builtins.stringLength name;
        in
        (lib.toUpper (builtins.substring 0 1 name)) + builtins.substring 1 (n - 1) name;

      startPage = name: svc:
        let
          od = svc.on_demand;
          title = if od.title != null then od.title else prettyName name;
          description = if od.description != null then od.description
            else "This service is starting up. The page will switch automatically when it is ready.";
          configJson = builtins.toJSON {
            service = name;
            inherit title description;
            accent = od.accent;
            wakeTimeout = od.wakeTimeout;
          };
        in
        pkgs.writeTextFile {
          name = "on-demand-start-${name}";
          destination = "/index.html";
          text = builtins.replaceStrings
            [ "@title@" "@description@" "@accent@" "@configJson@" ]
            [ title description od.accent configJson ]
            (builtins.readFile ./on_demand_start_page.html);
        };

      on_demand_fallback = name: svc: {
        "@on_demand_${name}" = {
          root = "${startPage name svc}";
          tryFiles = "/index.html =404";
          extraConfig = ''
            default_type "text/html";
            add_header Retry-After 3 always;
            add_header Cache-Control "no-store" always;
            add_header X-On-Demand-Starting "${name}" always;
          '';
        };

        "= /__on_demand/${name}.json" = {
          alias = "/run/on-demand/${name}.status";
          extraConfig = ''
            default_type "application/json";
            add_header Cache-Control "no-store" always;
          '';
        };

        "= /__on_demand/${name}.units.json" = {
          alias = "/run/on-demand/${name}.units";
          extraConfig = ''
            default_type "application/json";
            add_header Cache-Control "no-store" always;
          '';
        };
      };

      authPortal = "https://auth.${config.my.domains.public}";

      authBypassLocation = base: extra: base // extra // {
        extraConfig = "auth_request off;\n" + (extra.extraConfig or base.extraConfig or "");
      };

      authzLocation = {
        "/internal/authelia/authz" = {
          proxyPass = "http://127.0.0.1:9091/api/authz/auth-request";
          extraConfig = ''
            internal;
            auth_request off;
            proxy_pass_request_body off;
            proxy_method GET;
            proxy_set_header Content-Length "";
            proxy_set_header X-Original-URL $scheme://$http_host$request_uri;
            proxy_set_header X-Original-Method $request_method;
            proxy_set_header X-Forwarded-URI $request_uri;
          '';
        };
      };

      authServerConfig = ''
        auth_request /internal/authelia/authz;
        auth_request_set $auth_user $upstream_http_remote_user;
        auth_request_set $auth_groups $upstream_http_remote_groups;
        auth_request_set $auth_email $upstream_http_remote_email;
        error_page 401 =302 ${authPortal}/?rd=$scheme://$http_host$request_uri;
      '';

      authHeaders = ''
        proxy_set_header Remote-User $auth_user;
        proxy_set_header Remote-Email $auth_email;
        proxy_set_header Remote-Groups $auth_groups;
      '';

      add_auth_headers = location: location // {
        extraConfig = (location.extraConfig or "") + "\n" + authHeaders;
      };

      make_vhost = sub_domain: domain:
        let svc = get_webservice sub_domain;
          local = is_domain_local domain;
          on_demand = svc.on_demand != null;
          show_page = on_demand && svc.on_demand.showLoadingPage;
          auth_enabled = svc.auth == "authelia";
          base_locations =
            lib.optionalAttrs show_page (on_demand_fallback sub_domain svc)
            // {
              "/" = if on_demand && !(served_directly svc.root) then (svc.root // on_demand_root sub_domain svc) else svc.root;
            }
            // (if on_demand then on_demand_proxied_locations sub_domain svc else svc.locations);
          bypass_locations = lib.mapAttrs
            (name: extra: authBypassLocation (base_locations.${name} or { }) extra)
            svc.authBypass;
          authed_base_locations =
            if auth_enabled then lib.mapAttrs (_: add_auth_headers) base_locations else base_locations;
        in {
          name = "${sub_domain}.${domain}";
          value = {
            useACMEHost = lib.mkIf (config.my.domains.public != null) config.my.domains.public;
            forceSSL = config.my.domains.public != null;

            listenAddresses = [ "10.1.0.2" "10.2.0.1" "[fd00:11::2]" "[fd00:12::1]" ] ++ (if !local then [ "0.0.0.0" "[::]" ] else []);

            extraConfig = lib.optionalString auth_enabled authServerConfig;

            locations =
              authed_base_locations
              // lib.optionalAttrs auth_enabled authzLocation
              // bypass_locations;
          };
        };
    in {
      assertions = lib.concatLists (lib.mapAttrsToList (name: svc:
        let
          proxyPasses = lib.filter (p: p != null) (
            [ (svc.root.proxyPass or null) ]
            ++ lib.mapAttrsToList (_: location: location.proxyPass or null) svc.locations
          );
          unique = lib.unique proxyPasses;
        in
        lib.optional (lib.length unique > 1) {
          assertion = false;
          message = "my.web_services.${name}: all proxyPass values must be identical, got: ${lib.concatStringsSep ", " unique}";
        }
      ) (lib.filterAttrs (_: svc: svc.on_demand != null) config.my.web_services))
      ++ lib.optional (
        config.my.domains.public == null
        && lib.any (svc: svc.auth == "authelia") (lib.attrValues config.my.web_services)
      ) {
        assertion = false;
        message = "my.web_services.*.auth = \"authelia\" requires my.domains.public to be set for the Authelia portal.";
      };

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
