{
  flake.modules.homeManager.core = { pkgs, ...}: 
    let
      nix-rebuild = pkgs.writeShellScriptBin "nix-rebuild" ''
        cd /home/$USER/nixos/
        git add --all
        nh os switch --quiet --impure --keep-going . "$@"
        cd -
      '';

      nix-rebuild-pull = pkgs.writeShellScriptBin "nix-rebuild-pull" ''
        cd /home/$USER/nixos/
        git pull
        nh os switch --quiet --impure --keep-going . "$@"
        cd -
      '';

      nix-rebuild-local = pkgs.writeShellScriptBin "nix-rebuild-local" ''
        cd /home/$USER/nixos/
        git add --all
        nh os switch --quiet --impure --keep-going --builders "" . "$@"
        cd -
      '';

      nix-rebuild-asus = pkgs.writeShellScriptBin "nix-rebuild-asus" ''
        cd /home/$USER/nixos/
        git add --all
        nh os switch -H asus --build-host asus --target-host asus --quiet --impure --keep-going . "$@"
        cd -
      '';

      nix-rebuild-asus-private = pkgs.writeShellScriptBin "nix-rebuild-asus-private" ''
        cd /home/$USER/nixos/
        git add --all
        nh os switch -H asus --build-host asus-private --target-host asus-private --quiet --impure --keep-going . "$@"
        #nh os switch -H asus --target-host asus-private --quiet --impure --keep-going . "$@"
        cd -
      '';

      nix-rebuild-pigman = pkgs.writeShellScriptBin "nix-rebuild-pigman" ''
        cd /home/$USER/nixos/
        git add --all
        nh os switch -H pigman --build-host pigman --target-host pigman --quiet --impure --keep-going . "$@"
        cd -
      '';

      nix-build-iso = pkgs.writeShellScriptBin "nix-build-iso" ''
        cd /home/$USER/nixos/
        git add --all
        nh os build-image --image-variant iso -H iso --impure --keep-going --builders "" .
        cd -
      '';

      nix-update = pkgs.writeShellScriptBin "nix-update" ''
        cd /home/$USER/nixos/ 
        git add --all 
        nix flake update 
        cd -
      '';
    in {
      home.packages = with pkgs; [
        nix-rebuild 
        nix-rebuild-pull
        nix-rebuild-local
        nix-rebuild-asus
        nix-rebuild-asus-private
        nix-rebuild-pigman
        nix-build-iso
        nix-update
        nh
        nix-output-monitor
        nix-prefetch-github
        nix-weather

        git
      ];
    };
}
