{
  flake.modules.homeManager.waybar-desktop = { pkgs, ... }: 
    let 
      script = pkgs.writeScriptBin "show-keybinds" #fish
        ''
          #!${pkgs.fish}/bin/fish
          set config_file ~/.config/hypr/hyprland.conf
          set keybinds (grep -oP '(?<=bind=).*' $config_file)
          set keybinds (printf "%s\n" $keybinds | sed 's/,\([^,]*\)$/ = \1/' | sed 's/, exec//g' | sed 's/^,//g')
          printf "%s\n" $keybinds | rofi -dmenu -theme-str 'window {width: 50%;} listview {columns: 1;}'
        '';
    in {
      home.packages = [ script ];
    };
}
