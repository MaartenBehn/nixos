{
  flake.modules.homeManager.apps = { pkgs, ... }: {
    home.packages = (with pkgs; [ 
      nemo-with-extensions
    ]);

    dconf.settings = {
      "org/nemo/preferences" = {
        always-use-browser = true;
        # click-double-parent-folder = true;
        close-device-view-on-device-eject = true;
        date-font-choice = "auto-mono";
        date-format = "iso";
        last-server-connect-method = 3;
        quick-renames-with-pause-in-between = true;
        show-edit-icon-toolbar = false;
        show-full-path-titles = false;
        show-hidden-files = true;
        show-home-icon-toolbar = true;
        show-new-folder-icon-toolbar = true;
        show-open-in-terminal-toolbar = false;
        show-search-icon-toolbar = false;
        show-show-thumbnails-toolbar = false;
        thumbnail-limit = 10485760;
      };
      "org/nemo/preferences/menu-config" = {
        background-menu-open-as-root = false;
        selection-menu-open-as-root = false;
        selection-menu-open-in-terminal = false;
        selection-menu-scripts = false;
      };
      "org/nemo/search" = {
        search-reverse-sort = false;
        search-sort-column = "name";
      };
      "org/nemo/window-state" = {
        maximized = true;
        network-expanded = true;
        side-pane-view = "places";
        sidebar-bookmark-breakpoint = 2;
        sidebar-width = 220;
        start-with-sidebar = true;
      };
    };

    services.udiskie = {
      enable = true;
      settings = {
        # workaround for
        # https://github.com/nix-community/home-manager/issues/632
        program_options = {
          # replace with your favorite file manager
          file_manager = "${pkgs.nemo-with-extensions}/bin/nemo";
        };
      };
    };
  };

  flake.modules.nixos.apps = { config, lib, ... }: {
    preservation.preserveAt."/persistent".users.${config.my.username}.directories = [
      ".config/nemo"
      ".local/share/nemo"
    ];

    systemd.tmpfiles.settings."50-user-udiskie" = lib.mkIf config.preservation.enable {
      "/home/${config.my.username}/.config/udiskie".d = {
        user = config.my.username;
        group = "users";
        mode = "0755";
      };
    };
  };
}
