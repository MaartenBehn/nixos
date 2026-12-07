{ inputs, config, ... }: 
let 
  version = config.version;
in {
  flake-file.inputs = {
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  imports = [ inputs.home-manager.flakeModules.home-manager ];

  flake.modules = {
    nixos.core = {
      imports = [ inputs.home-manager.nixosModules.home-manager ];

      home-manager = {
        useGlobalPkgs = true;
        useUserPackages = true; 
        extraSpecialArgs.inputs = inputs;
        backupFileExtension = "backup";
      };
    };

    homeManager.core = { lib, config, ... }: {
      programs.home-manager = {
        enable = true;
      };

      home.username = config.username;
      home.stateVersion = version;  
      home.homeDirectory = lib.mkIf (config.username != "root") "/home/${config.username}";
    };
  };
}
