{
  flake.modules.nixos.server = { pkgs, config, ... }: {
    systemd.services.filebrowser = {
      path = with pkgs; [
        filebrowser
        getent
      ];
      script = "filebrowser --address 127.0.0.1 --port 8089 --database /home/${config.my.username}/filebrowser.db";
      serviceConfig.User = config.my.username;
      wantedBy = [ ];
      wants = [ "network.target" ];
      after = [ "network.target" ];
    };

    my.web_services."files" = {
      domains = "all";
      root.proxyPass = "http://127.0.0.1:8089/"; 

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
