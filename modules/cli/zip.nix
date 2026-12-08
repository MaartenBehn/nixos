{
  flake.modules.homeManager.cli = { pkgs, ... }: {
    home.packages = with pkgs; [
      (writeScriptBin "compress" #fish
      ''
        #!${pkgs.fish}/bin/fish
        if test (count $argv) -eq 1
            tar -cvzf "$argv[1].tar.gz" $argv[1]
        else
            echo "Wrong number of arguments..."
        end
      '')
      (writeScriptBin "extract" #fish
      ''
        #!${pkgs.fish}/bin/fish
        for i in $argv
            tar -xvzf $i
            break
        end
      '')
    ];
  };
}
