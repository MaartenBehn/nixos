{
  flake.modules.homeManager.hyprland = { pkgs, ... }: {
      home.packages = with pkgs; [
        jq
        (writeScriptBin "hyprcwd" #fish
          ''
            #!${pkgs.fish}/bin/fish
            set pid (hyprctl activewindow -j | jq '.pid')
            set ppid (pgrep --newest --parent "$pid")
            set dir (readlink /proc/"$ppid"/cwd; or echo "$HOME")
            test -d "$dir"; and echo "$dir"; or echo "$HOME"
        '')
      ];
    };
}
