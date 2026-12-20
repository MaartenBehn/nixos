{
  flake.modules.nixos.server = { pkgs, config, lib, ... }: {
    services.authelia.instances.main.settings.access_control.rules = [
      {
        domain = [ "files.${config.my.domains.public}" ]
          ++ lib.optional (config.my.domains.local != null) "files.${config.my.domains.local}";
        subject = "group:admin";
        policy = "one_factor";
      }
      {
        domain = [ "files.${config.my.domains.public}" ]
          ++ lib.optional (config.my.domains.local != null) "files.${config.my.domains.local}";
        policy = "deny";
      }
    ];

    systemd.services.filebrowser = {
      path = with pkgs; [
        filebrowser
        getent
      ];
      script = "filebrowser --address 127.0.0.1 --port 8089 --database /home/${config.my.username}/filebrowser.db";
      preStart = ''
        fb="${pkgs.filebrowser}/bin/filebrowser"
        db="/home/${config.my.username}/filebrowser.db"

        "$fb" config set \
          --database "$db" \
          --auth.method proxy \
          --auth.header Remote-User

        if "$fb" --database "$db" users find admin >/dev/null 2>&1; then
          if "$fb" --database "$db" users find ${config.my.username} >/dev/null 2>&1; then
            "$fb" --database "$db" users rm ${config.my.username}
          fi
          "$fb" --database "$db" users update admin --username ${config.my.username} >/dev/null
        fi
      '';
      serviceConfig.User = config.my.username;
      wantedBy = [ ];
      wants = [ "network.target" ];
      after = [ "network.target" ];
    };

    my.web_services."files" = {
      domains = "all";
      auth = "authelia";
      root.proxyPass = "http://127.0.0.1:8089/"; 

      locations = {
        "/share/" = { proxyPass = "http://127.0.0.1:8089/"; };
        "/api/public/" = { proxyPass = "http://127.0.0.1:8089/"; };
        "/static/" = { proxyPass = "http://127.0.0.1:8089/"; };
      };

      authBypass = {
        "/share/" = { };
        "/api/public/" = { };
        "/static/" = { };
      };

      on_demand = {
        startUnits = [ "filebrowser.service" ];
        stopUnits = [ "filebrowser.service" ];
        idleTimeout = 900;
        wakeTimeout = 300;
        check = pkgs.writeScriptBin "on-demand-check-files" #fish
          ''
          #!${pkgs.fish}/bin/fish
          ${pkgs.curl}/bin/curl --fail --silent --show-error --max-time 5 \
              --output /dev/null \
              http://127.0.0.1:8089/health
          '';
      };
    };
  };
}
