{
  flake.modules.homeManager.cli = { pkgs, ... }: {
    home.packages = [ pkgs.nvtopPackages.intel ];
  };

  # Not worth a entire new nixpkgs

  #flake-file.inputs = {
  #  nixpkgs-2505.url = "github:nixos/nixpkgs/release-25.05";
  #};

  #flake.modules.homeManager.cli = { pkgs, pkgs-2505, config, ... }: {
  #  home.packages = if config.my.host == "laptop" then 
  #    [ pkgs.nvtopPackages.intel ]
  #  else 
  #    [ pkgs-2505.nvtopPackages.nvidia ];
  #};
}
