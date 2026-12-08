{
  flake.modules.nixos.core = {
    nix.optimise.automatic = true;
    nix.settings.auto-optimise-store = true;
    nix.gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 5d";
    };
  };

  flake.modules.homeManager.core = { pkgs, ... }: {
    home.packages = with pkgs; [
      (writeScriptBin "nix-clean" #fish
      ''
        #!${pkgs.fish}/bin/fish
        sudo nix-collect-garbage --delete-older-than 5d; and nix-store --optimise
      '')
      (writeScriptBin "nix-store-size" #fish
      ''
        #!${pkgs.fish}/bin/fish
        du -BM /nix/store/ | sort -n
      '')
    ];
  };
}
