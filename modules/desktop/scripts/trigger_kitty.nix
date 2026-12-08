{
  flake.modules.homeManager.hyprland = { pkgs, ... }: {
    home.packages = [
      (pkgs.writeScriptBin "trigger_kitty" #fish
        ''
          #!${pkgs.fish}/bin/fish
          set PID (hyprctl clients -j | jq '.[] | select(.class=="kitty_main") | .pid')

          if test -z "$PID"
            hyprctl dispatch -- exec [maximize] 'kitty --class kitty_main' 
          else
            kill $PID
          end
        '')
    ];
  };
}
