{
  flake-file.inputs = {
    spectra = {
      url = "github:spectra-org/shell";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  flake.modules.nixos.spectra = { config, inputs, ... }: {
    imports = [ inputs.spectra.nixosModules.default ];

    programs.spectra = {
      users = [ config.my.username ];
      recording.enable = true;
      brightness.enable = true;
      vault = {
        autofill.enable = true;
        passkeys.enable = true;
      };
      files.portal.enable = true;
    };
  };

  flake.modules.homeManager.spectra = { pkgs, inputs, ... }: {
    imports = [ 
      inputs.spectra.homeManagerModules.default 
    ];

    programs.spectra = {
      shell.enable = true;
      shell.settings = {
        notifications = {
          enable = true;
          history.place = "drawer";
        };
        #launcher.hidden = config.my.desktop.hiddenApps;
        bar = {
          entries = [ "plugin:workspace-windows" "plugin:inactive-workspaces" "spacer" "privacy" "plugin:system-resources" "modes" "tray" "connect" "audio" "status" "clock" ];
          workspaces = {
            look = "numbers";
            only = "all";
          };
          privacy.show = "used";
          status.icons = [ "bluetooth" "wifi" "battery" ];
          audio = {
            step = 0.05;
            max = 1.5;
          };
          tray = {
            rest_collapsed = false;
            menu_icons = "glyphs";
            tint = "spread";
            groups = [];
          };
        };
        lock = {
          at_start = true;
          entries = ["clock" "date" "password" "weather" "battery" "media" "calendar" "notifications"];
          privacy.notifications = "full";
          fingerprint = "auto";
        };
        clock.widget = {
          enable = true;
          monitor = "right-of-main";
        };
        monitors.media = "left-of-main";
        compat.caelestia_shortcuts = true;
        polkit.enable = true;
        weather.widget = {
          monitor = "left-of-main";
          follow = "covered";
          place = "dock";
          position = "top-right";
          look = "tiles";
          hours = "curve";
        };
        media.widget = {
          monitor = "left-of-main";
          place = "dock";
          position = "bottom-right";
          look = "app";
          switcher = "bubbles";
        };
        sharing.indicator = {
          frame = true;
          frame_monitors = "shared";
        };
        wallpaper = {
          dir = "~/nixos/assets/wallpapers/";
          enable = true;
          fit = "cover";
          modes = { };
          picker_choices = false;
          private = [ ];
          rotation.enable = false;
          rotation.folder = "";
          rotation.minutes = 30;
          share_linger_s = 0;
          thumbnails = true;
        };
        theme.source = "wallpaper";
      };

      calendar = {
        enable = true;
        settings = {
          enable = true;
          widget = {
            monitor = "left-of-main";
            enable = true;
            place = "dock";
            dock = "panel";
            position = "top-right";
          };
        };
      };

      music = {
        enable = true;
        settings = {
          enable = true;
          lyrics.online = true;
        };
      };

      vault = {
        enable = true;
        settings = {
          autofill.enable = true;
          passkeys.enable = true;
          unlock = {
            fingerprint.enable = true;
            keyring = true;
          };
        };
      };

      files.enable = true;
      connect.enable = true;

      # until the first wallpaper is read
      #shell.settings.theme.scheme = "${pkgs.base16-schemes}/share/themes/${style.scheme}.yaml";
      theming = {
        enable = true;
        apps = ["hyprland" "gtk" "icons" "palette" "dconf" "kvantum"];
        stylixTargetsOff = ["all"];
        portal.activation = true;
        #settings.web.styles = config.my.browser.themedSites;
      };
    };

    wayland.windowManager.hyprland.settings.config = {
      general = {
        gaps_in = 2;
        gaps_out = 5;
        border_size = 1;
      };
      decoration.rounding = 10;
      cursor.hotspot_padding = 1;
    };
  };
}
