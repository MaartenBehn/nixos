{
  flake.modules.homeManager.waybar-desktop = { pkgs, config, ... }:
    let 
      wallpaper-picker = pkgs.writeScriptBin "wallpaper-picker" #fish
        ''
          #!${pkgs.fish}/bin/fish
          hyprctl dispatch 'hl.dsp.exec_cmd("waypaper", { float = true; size = "925 615" })'
        ''; 

      save-wallpaper-for-layout = pkgs.writeScriptBin "save-wallpaper-for-layout" #fish
        ''
          #!${pkgs.fish}/bin/fish
          if test (count $argv) -eq 0
            echo "Post: no wallpaper arg"
            exit
          end

          set layout (current-layout)
          mkdir -p ~/.config/layout/
          cd ~/.config/layout/
          echo "$argv[1]" > "$layout-wallpaper"
        '';

      wallpaper-for-layout = pkgs.writeScriptBin "wallpaper-for-layout" #fish
        ''
          #!${pkgs.fish}/bin/fish
          if test (count $argv) -eq 0
            echo "Give a layout name"
            exit
          end

          set file "$argv[1]-wallpaper"

          mkdir -p ~/.config/layout/
          cd ~/.config/layout/
          if test ! -f $file
            echo "/home/${config.my.username}/nixos/assets/wallpapers/nixos.png"
          else 
            cat $file
          end
        '';

      set-wallpaper = pkgs.writeScriptBin "set-wallpaper" #fish
        ''
          #!${pkgs.fish}/bin/fish
          if test (count $argv) -eq 0
            echo "Please give a path to a wallpaper file"
            exit
          end

          set animations "outer" "center" "any" "wipe"
          set random_animation $animations[(random 1 (count $animations))]

          if test "$random_animation" = "wipe"
            awww img --transition-type="wipe" --transition-angle=135 $argv[1] &
          else
            awww img --transition-type="$random_animation" $argv[1] &
          end  
        ''; 
    in {
      home.packages = (with pkgs; [ 
        jq
        waypaper
        wallpaper-picker
        save-wallpaper-for-layout
        wallpaper-for-layout    
        set-wallpaper
      ]);

      xdg.configFile."waypaper/config.ini".text = ''
        [Settings]
        language = en
        folder = ~/nixos/assets/wallpapers
        monitors = All
        wallpaper = ~/nixos/assets/wallpapers/nixos.png
        backend = awww
        fill = fill
        sort = name
        color = #ffffff
        subfolders = False
        show_hidden = False
        show_gifs_only = False
        post_command = pkill .waypaper-wrapp && save-wallpaper-for-layout $wallpaper
        number_of_columns = 3
        awww_transition_type = any
        awww_transition_step = 90
        awww_transition_angle = 0
        awww_transition_duration = 2
        awww_transition_fps = 60
        use_xdg_state = False
      '';
    };

  flake.modules.nixos.hyprland = { config, lib, ... }: {
    systemd.tmpfiles.settings."50-user-waypaper" = lib.mkIf config.preservation.enable {
      "/home/${config.my.username}/.config/waypaper".d = {
        user = config.my.username;
        group = "users";
        mode = "0755";
      };
    };
  };
}
