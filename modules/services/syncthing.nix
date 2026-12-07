{
  flake.modules.nixos.syncthing = { config, ... }: {
    services = {
      syncthing = {
        enable = true;
        user = "${config.my.username}";
        dataDir = "/home/${config.my.username}/";                      # Default folder for new synced folders
        configDir = "/home/${config.my.username}/.config/syncthing";   # Folder for Syncthing's settings and keys
        overrideDevices = false;
        overrideFolders = false;
      };
    };
  };
}
