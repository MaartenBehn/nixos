{ inputs, ... }: {
  flake-file.inputs = {
    nix-inspect = {
      url = "github:bluskript/nix-inspect";
      #inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
  };

  flake.modules.homeManager.core = { system, ... }: {
    home.packages = [
      inputs.nix-inspect.packages."${system}".default
    ];
  }; 
}
