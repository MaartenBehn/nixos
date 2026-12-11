# Commands:
# - nix-locate
# - , <any not installed programm>
# - nix-search 
# - nix-search-local 

{ inputs, ... }: {
  flake-file.inputs = {
    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  flake.modules.homeManager.core = { pkgs, ... }: {
    imports = [ inputs.nix-index-database.homeModules.default ];

    programs.nix-index.enable = true;
    programs.command-not-found.enable = false;
    programs.nix-index-database.comma.enable = true;

    home.packages = with pkgs; [
      nix-search-cli
      (writeScriptBin "nix-search-local" #fish
      ''
        #!${pkgs.fish}/bin/fish
        fd /nix
      '')
      fd
    ];
  };
}
