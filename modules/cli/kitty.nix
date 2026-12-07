{
  flake.modules.nixos.apps-minimal = { config, lib, ... }: {

    # TODO move to home manager as soon as it become avaliable
    xdg.terminal-exec = {
      enable = true;
      settings = {
        default = [
          "kitty.desktop"
        ];
      };
    };

    systemd.tmpfiles.settings."50-user-kitty" = lib.mkIf config.preservation.enable {
      "/home/${config.my.username}/.config/kitty".d = {
        user = config.my.username;
        group = "users";
        mode = "0755";
      };
    };
  };

  flake.modules.homeManager.apps-minimal = { config, ... }: {
    programs.kitty = {
      enable = config.home.sessionVariables.terminal == "kitty";

      themeFile = "gruvbox-dark-hard";

      font = {
        name = "JetBrainsMono Nerd Font";
        size = 12;
      };
     
      settings = {
        confirm_os_window_close = 0;
        background_opacity = (if config.wayland.windowManager.hyprland.enable then "0.66" else "1.0");
        scrollback_lines = 10000;
        enable_audio_bell = false;
        mouse_hide_wait = 60;
        window_padding_width = 5;
        copy_on_select = "yes";
        clear_all_shortcuts = "yes";

        ## Tabs
        tab_title_template = "{index}";
        active_tab_font_style = "normal";
        inactive_tab_font_style = "normal";
        tab_bar_style = "powerline";
        tab_powerline_style = "angled";
        active_tab_foreground = "#FBF1C7";
        active_tab_background = "#7C6F64";
        inactive_tab_foreground = "#FBF1C7";
        inactive_tab_background = "#3C3836";
      };

      
      keybindings = {
        "ctrl+shift+c" = "copy_to_clipboard";
        "ctrl+shift+v" = "paste_from_clipboard";
        "ctrl+plus" = "change_font_size all +2.0";
        "ctrl+minus" = "change_font_size all -2.0";
      };
    };
  };

  flake.modules.homeManager.cli = { pkgs, ... }: {
    home.packages = with pkgs; [
      kitty.terminfo
    ];
  };
}
