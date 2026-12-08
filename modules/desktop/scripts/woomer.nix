{
  flake.modules.homeManager.hyprland = {pkgs, ... }: 
    let
      script = pkgs.writeScriptBin "woomer-current" #fish
        ''
          #!${pkgs.fish}/bin/fish
          woomer --monitor (hyprctl activeworkspace -j | jq -r .monitor)
        ''; 
    in {
      home.packages = [ 
        pkgs.woomer
        script 
      ];
    };
}
