{
  flake.modules.nixos.server = { pkgs, config, ... }: {
    systemd.services.filebrowser = {
      path = with pkgs; [
        filebrowser
        getent
      ];
      script = "filebrowser --address 127.0.0.1 --port 8089 --database /home/${config.my.username}/filebrowser.db";
      wantedBy = [ ];
      wants = [ "network.target" ];
      after = [ "network.target" ];
    };

    my.web_services."files" = {
      domains = "all";
      root.proxyPass = "http://127.0.0.1:8089/"; 

      onDemand = {
        startUnits = [ "filebrowser.service" ];
        stopUnits = [ "filebrowser.service" ];
        idleTimeout = 60;
        wakeTimeout = 300;
      };
    };
  };
}
