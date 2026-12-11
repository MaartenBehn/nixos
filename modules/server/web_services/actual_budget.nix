{
  flake.modules.nixos.server = { pkgs, pkgs-unstable, lib, config, ... }: 
    let 
      actual_server_folder = "/var/lib/actual-server/";
      user_files = "user-files";
      server_files = "server-files";
      data_dir = "${actual_server_folder}data";

      configFile = pkgs.writeText "config.json" (builtins.toJSON
        {
          trustedProxies = [ "127.0.0.1" ];
          userFiles = actual_server_folder + user_files;
          serverFiles = actual_server_folder + server_files;
        });
    in {
      my.backups.actual_server = {
        paths = [ "${actual_server_folder}${user_files}" "${actual_server_folder}${server_files}" ];
        group = "actual";
        repos.fritz_behns = {
          externalPath = "/volume1/BackUp/asus_server/actual";
          startAt = "*-*-* 03:00";
        };
      };

      systemd.services."actual-server" = {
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
          UMask = "0027";
        };
      };

      my.web_services."budget" = {
        domains = "public";
        root = {
          proxyPass = "http://127.0.0.1:5006/";
          proxyWebsockets = true;

          extraConfig = ''
          proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
          proxy_set_header Host $host;
          '';
        };

        locations."/sync" = {
          proxyPass = "http://127.0.0.1:5006/";
          extraConfig = ''
            proxy_read_timeout 3600s;
            proxy_send_timeout 3600s;
            proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
            proxy_set_header Host $host;
          '';
        };

        on_demand = {
          startUnits = [ "actual-server.service" ];
          stopUnits = [ "actual-server.service" ];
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
      };
    # The backup job above reads as group "actual"; files created by the
    # server inherit that group thanks to the setgid bit.
    users.groups.actual = { };

    preservation.preserveAt."/persistent".directories = [
      {
        directory = "/var/lib/actual-server";
        user = "root";
        group = "actual";
        mode = "2750";
      }
    ];
    };
}
