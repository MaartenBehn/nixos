{
  flake.modules.nixos.server = { pkgs, config, ... }: {
    systemd.services.filebrowser = {
      path = with pkgs; [
        filebrowser
        getent
      ];
      script = "filebrowser --address 127.0.0.1 --port 8089 --database /home/${config.my.username}/filebrowser.db";
      wantedBy = [ "multi-user.target" ];
      wants = [ "network.target" ];
      after = [ "network.target" ];
    };

    my.web_services."files".root.proxyPass = "http://127.0.0.1:8089/"; 
  };
}
