{
  flake.modules.homeManager.waybar-desktop = { pkgs, ... }: 
    let 
      toggle_blur = pkgs.writeScriptBin "toggle_blur" #fish
        ''
          #!${pkgs.fish}/bin/fish
          if hyprctl getoption decoration:blur:enabled | grep "int: 1" > /dev/null
            hyprctl keyword decoration:blur:enabled false > /dev/null
          else
            hyprctl keyword decoration:blur:enabled true > /dev/null
          end
        '';
      
      toggle_oppacity = pkgs.writeScriptBin "toggle_oppacity" #fish
        ''
          #!${pkgs.fish}/bin/fish
          if hyprctl getoption decoration:active_opacity | grep "float: 1" > /dev/null
            hyprctl keyword decoration:active_opacity 0.90 > /dev/null
            hyprctl keyword decoration:inactive_opacity 0.90 > /dev/null
          else
            hyprctl keyword decoration:active_opacity 1 > /dev/null
            hyprctl keyword decoration:inactive_opacity 1 > /dev/null
          end
        '';

      toggle_waybar = pkgs.writeScriptBin "toggle_waybar" #fish
        ''
          #!${pkgs.fish}/bin/fish
          set SERVICE ".waybar-wrapped"

          if pgrep -x "$SERVICE" > /dev/null
            pkill -9 waybar
          else
            runbg waybar
          end
        '';

    in {
      home.packages = (with pkgs; [
        toggle_blur
        toggle_oppacity
        toggle_waybar
      ]);
    };
}
