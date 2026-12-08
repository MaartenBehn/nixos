{
  flake.modules.homeManager.cli = { pkgs, ... }: {
    home.packages = with pkgs; [
      (writeScriptBin "screenshot" #fish
      ''
        #!${pkgs.fish}/bin/fish
        set dir "$HOME/Pictures/Screenshots"
        set time (date +'%Y_%m_%d_at_%Hh%Mm%Ss')
        set file "$dir/Screenshot_$time.png"

        function copy
          grimblast --notify --freeze copy area
        end

        function save
          grimblast --notify --freeze save area "$file"
        end

        function swappy_
          grimblast --notify --freeze save area "$file"
          swappy -f "$file"
        end

        function md
          grim -g (slurp) - | tesseract - - | wl-copy
        end

        if not test -d "$dir"
          mkdir -p "$dir"
        end

        if test "$argv[1]" = "--copy"
          copy
        else if test "$argv[1]" = "--save"
          save
        else if test "$argv[1]" = "--swappy"
          swappy_
        else if test "$argv[1]" = "--md-copy"
          md
        else
          echo -e "Available Options: --copy --save --swappy --md-copy"
        end

        exit 0
      '')
    ];
  };
}
