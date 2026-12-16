{
  flake.modules.nixos.server = { pkgs, pkgs-unstable, lib, config, ... }: 
    let 
      actual_server_folder = "/var/lib/actual-server";
      user_files = actual_server_folder + "/user-files";
      server_files = actual_server_folder + "/server-files";
      data_dir = actual_server_folder + "/data";

      configFile = pkgs.writeText "config.json" (builtins.toJSON
        {
          trustedProxies = [ "127.0.0.1" ];
          userFiles = user_files;
          serverFiles = server_files;
        });
    in {
      users.users.actual = {
        isSystemUser = true;
        group = "actual";
      };

      users.groups.actual = {};

      my.backups.actual-budget = {
        paths = [ user_files server_files data_dir ];
        group = "actual";
        repos.fritz_behns = {
          externalPath = "/volume1/BackUp/asus_server/actual_budget";
          startAt = "*-*-* 03:00";
        };
      };

      systemd.services.actual-budget = {
        environment = {
          ACTUAL_CONFIG_PATH = configFile;
          ACTUAL_DATA_DIR = data_dir;
          DEBUG = "*";
        };

        path = [ pkgs-unstable.actual-server ];
        script = "actual-server --config ${configFile}";
        wantedBy = lib.mkForce [ ];
        wants = [ "network.target" ];
        after = [ "network.target" ];

        serviceConfig = {
          User = "actual";      
          UMask = "0027";
        };
      };

      my.web_services."budget" = {
        domains = "public";
        root = {
          proxyPass = "http://127.0.0.1:5006/";
          proxyWebsockets = true;

          extraConfig = ''
          proxy_hide_header Cross-Origin-Embedder-Policy;
          proxy_hide_header Cross-Origin-Opener-Policy;

          # Explicitly set mandatory security headers
          add_header Cross-Origin-Embedder-Policy "require-corp" always;
          add_header Cross-Origin-Opener-Policy "same-origin" always;
          add_header Origin-Agent-Cluster "?1" always;

          proxy_set_header Host $host;
          proxy_set_header X-Real-IP $remote_addr;

          proxy_read_timeout 3600s;
          proxy_send_timeout 3600s;
          '';
        };

        /*
        locations."/sync" = {
          proxyPass = "http://127.0.0.1:5006/";
          extraConfig = ''
            proxy_read_timeout 3600s;
            proxy_send_timeout 3600s;
            proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
            proxy_set_header Host $host;
          '';
        };

        locations."/poll-auth" = {
          proxyPass = "http://127.0.0.1:5006/";
          extraConfig = ''
            proxy_read_timeout 3600s;
            proxy_send_timeout 3600s;
            proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
            proxy_set_header Host $host;
          '';
        };

        on_demand = {
          startUnits = [ "actual-budget.service" ];
          stopUnits = [ "actual-budget.service" ];
          idleTimeout = 900;
          wakeTimeout = 300;
          check = pkgs.writeScriptBin "on-demand-check-budget" #fish
            ''
            #!${pkgs.fish}/bin/fish
            ${pkgs.curl}/bin/curl --fail --silent --show-error --max-time 5 \
                http://127.0.0.1:5006/health \
              | ${pkgs.gnugrep}/bin/grep -q '"UP"'
            '';
        };
        */
      };

    preservation.preserveAt."/persistent".directories = [
      {
        directory = user_files;
        user = "actual";
        group = "actual";
        mode = "2750";
      }
      {
        directory = server_files;
        user = "actual";
        group = "actual";
        mode = "2750";
      }
      {
        directory = data_dir;
        user = "actual";
        group = "actual";
        mode = "2750";
      }
    ];
  };
}
