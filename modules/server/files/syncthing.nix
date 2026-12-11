{
  flake.modules.nixos.server = {
    my.permissions.dataGroups.media.members = [ "syncthing" ];

    services = {
      syncthing = {
        enable = true;
        user = "syncthing";
        dataDir = "/var/lib/syncthing/default";      # Default folder for new synced folders
        configDir = "/var/lib/syncthing/config";  # Folder for Syncthing's settings and keys
        guiAddress = "0.0.0.0:8384";
        settings.gui = {
          user = "stroby";
          password = "Syncthing+240803";
        };
        overrideDevices = false;
        overrideFolders = false;
      };
    };

    # Syncthing ports: 8384 for remote access to GUI
    # 22000 TCP and/or UDP for sync traffic
    # 21027/UDP for discovery
    # source: https://docs.syncthing.net/users/firewall.html
    networking.firewall.allowedTCPPorts = [ 22000 ];
    networking.firewall.allowedUDPPorts = [ 22000 21027 ];

    users.groups.notes.members = [ "syncthing" ];

    my.web_services."syncthing" = {
      domains = "local";
      root = {
        proxyPass = "http://127.0.0.1:8384/"; 
      };
    };
    preservation.preserveAt."/persistent".directories = [
      "/var/lib/syncthing"
    ];
  };
}
