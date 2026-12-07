{ inputs, ... }: {
  flake-file.inputs.agy-nix = {
    url = "github:mastratisi/agy-nix";
    inputs.nixpkgs.follows = "nixpkgs-unstable";
  };

  flake.modules.homeManager.cli-full = { config, ... }: {
    home.packages = [ inputs.agy-nix.packages.${config.my.system_type}.antigravity-cli ];
  };

  flake.modules.nixos.cli-full = { config, ... }: {
    preservation.preserveAt."/persistent".users.${config.my.username}.directories = [
      ".gemini"
    ];
  };
}


