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
      vault.passkeys.enable = true;
      files.portal.enable = true;
    };
  };

  flake.modules.homeManager.spectra = { pkgs, inputs, ... }: {
    imports = [ 
      inputs.spectra.homeManagerModules.default 
    ];

    programs.spectra.vault.settings.unlock.keyring = true;

    programs.spectra = {
      shell.enable = true;
      shell.settings = {
        notifications = {
          enable = true;
          history.place = "drawer";
        };
        #launcher.hidden = config.my.desktop.hiddenApps;
        bar = {
          entries = ["workspaces" "spacer" "privacy" "modes" "tray" "status" "audio" "connect" "clock"];
          workspaces = {
            look = "numbers";
          };
          privacy.show = "used";
          status.icons = [ "bluetooth" "battery" ];
          audio = {
            step = 0.05;
            max = 1.5;
          };
          tray = {
            rest_collapsed = true;
            menu_icons = "glyphs";
            tint = "spread";
            groups = [];
          };
        };
        lock = {
          at_start = true;
          entries = ["clock" "date" "password" "weather" "battery" "media" "calendar" "notifications"];
          privacy.notifications = "full";
        };
        monitors.media = "left-of-main";
        clock.widget = {
          enable = true;
          monitor = "right-of-main";
        };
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
        autofill.enable = true;
        passkeys.enable = true;
        browser.enable = true;
        settings.unlock.fingerprint.enable = true;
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

    wayland.windowManager.hyprland.extraConfig = #lua
    ''
      local mainMod = "SUPER"

      local function exec(cmd)
        return hl.dsp.exec_cmd(cmd)
      end

      local function global(name)
        return hl.dsp.global("spectra:" .. name)
      end

      hl.bind(mainMod .. " + D", global("launcher"))
      hl.bind(mainMod .. " + BACKSPACE", global("lock"))
      hl.bind(mainMod .. " + S", global("screenshot"))
      hl.bind(mainMod .. " + SHIFT + S", global("settings"))
      hl.bind("CTRL + SUPER + R", exec("spectra record"))
      hl.bind("ALT + SUPER + R", exec("spectra record --region"))
      hl.bind(mainMod .. " + N", global("history"))
      hl.bind(mainMod .. " + W", global("wallpaper"))

      -- on release, so the modifiers are up when it types
      hl.bind(mainMod .. " + SHIFT + P", global("passwords_fill"), { release = true, description = "spectra:passwords_fill" })

      -- bindr (release-triggered)
      hl.bind("CTRL + SUPER + SHIFT + R", exec("systemctl --user restart spectra.service"), { release = true })

      -- bindl (works while locked)
      hl.bind("XF86MonBrightnessUp", global("brightness_up"), { locked = true })
      hl.bind("XF86MonBrightnessDown", global("brightness_down"), { locked = true })

      -- restore lock
      hl.bind("CTRL + SUPER + BACKSPACE", exec("systemctl --user start spectra.service"), { locked = true })
      hl.bind("CTRL + SUPER + BACKSPACE", exec("spectra lock --wait"), { locked = true })

      -- bindle (locked + repeats while held)
      hl.bind("XF86AudioMute", global("volume_mute"), { locked = true, repeating = true })
      hl.bind("XF86AudioRaiseVolume", global("volume_up"), { locked = true, repeating = true })
      hl.bind("XF86AudioLowerVolume", global("volume_down"), { locked = true, repeating = true })
    '';
  };
}
