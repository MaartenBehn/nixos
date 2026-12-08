{
  flake.modules.homeManager.hyprland = {pkgs, ... }: {
    home.packages = with pkgs; [
      kitty
      (writeScriptBin "open_vim_cheat_sheet" #fish
        ''
          #!${pkgs.fish}/bin/fish
          hyprctl dispatch -- exec 'kitty --class kitty_vim nvim ~/Notes/Cards/vim\ bindings.md' 
        '') 
    ];
  };
}
