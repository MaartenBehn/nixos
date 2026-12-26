{
  flake.modules.homeManager.apps-minimal = { pkgs, ... }: {
    home.packages = (with pkgs; [
      gnome-disk-utility # sudo -E gnome-disks for it to work
    ]);
  };

  flake.modules.homeManager.apps = { pkgs, pkgs-unstable, ... }: {
    home.packages = (with pkgs; [
      # default apps 
      mpv                               # simple video player
      evince                            # simple pdf viewer
      imv                               # simple image viewer
      f3d                               # simple 3d model viewer

      xdg-utils

      # GUI Apps
      #vlc                               # video player 
      #libreoffice
      onlyoffice-desktopeditors
      pdfarranger
      pkgs-unstable.obsidian

      webcamoid
      obs-studio

      #spotify
      pkgs-unstable.signal-desktop
      #obs-studio
      #telegram-desktop
      discord

      #filezilla        
      gimp                               # image editing
      kdePackages.kdenlive
      #pitivi                            # video editing
      #audacity                          # Audio editing
      blender                          # 3d modling software
      kicad                            # schematic and bcd desinger

      #unityhub 
      #vscode
      #arduino

      bleachbit                         # cache cleaner
      qalculate-gtk

      #soulseekqt
      #webull-desktop

      zoom-us
      #prismlauncher
    ]);
  };

  flake.modules.nixos.apps-minimal = { config, ... }: {
    preservation.preserveAt."/persistent".users.${config.my.username}.directories = [
      ".config/mozilla"
      ".config/zen"
    ];
  };

  flake.modules.nixos.apps = { config, ... }: {
    preservation.preserveAt."/persistent".users.${config.my.username} = {
      directories = [
        ".local/state/mpv"
        ".config/onlyoffice"
        ".local/share/onlyoffice"
        ".config/pdfarranger"
        ".config/obsidian"
        ".config/Webcamoid"
        ".config/obs-studio"
        ".config/Signal"
        ".config/discord"
        ".config/GIMP"
        ".local/share/kdenlive"
        ".config/blender"
        ".config/kicad"
        ".local/share/kicad"
        ".config/bleachbit"
        ".config/qalculate"
        ".local/share/qalculate"
        ".zoom"
      ];
      files = [
        ".config/kdenliverc"
        ".config/zoomus.conf"
      ];
    };
  };
}
