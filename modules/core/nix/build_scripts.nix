{
  flake.modules.homeManager.core = { pkgs, ...}: 
    let
      nix-rebuild = pkgs.writeScriptBin "nix-rebuild" #fish
      ''
          #!${pkgs.fish}/bin/fish
          cd /home/$USER/nixos/
          git add --all
          nh os switch --quiet --impure --keep-going . $argv
          cd -
        '';

        nix-rebuild-pull = pkgs.writeScriptBin "nix-rebuild-pull" #fish
        ''
          #!${pkgs.fish}/bin/fish
          cd /home/$USER/nixos/
          git pull
          nh os switch --quiet --impure --keep-going . $argv
          cd -
        '';

        nix-rebuild-local = pkgs.writeScriptBin "nix-rebuild-local" #fish
        ''
          #!${pkgs.fish}/bin/fish
          cd /home/$USER/nixos/
          git add --all
          nh os switch --quiet --impure --keep-going --builders "" . $argv
          cd -
        '';

        nix-rebuild-asus = pkgs.writeScriptBin "nix-rebuild-asus" #fish
        ''
          #!${pkgs.fish}/bin/fish
          cd /home/$USER/nixos/
          git add --all
          nh os switch -H asus --target-host asus \
            -o "$HOME/.local/share/nix/gcroots/asus-last" \
            --quiet --impure --keep-going . $argv
          cd -
        '';

        nix-rebuild-asus-private = pkgs.writeScriptBin "nix-rebuild-asus-private" #fish
        ''
          #!${pkgs.fish}/bin/fish
          cd /home/$USER/nixos/
          git add --all
          nh os switch -H asus --target-host asus-private \
            -o "$HOME/.local/share/nix/gcroots/asus-last" \
            --quiet --impure --keep-going . $argv
          cd -
        '';

        nix-rebuild-asus-private-remote = pkgs.writeScriptBin "nix-rebuild-asus-private-remote" #fish
        ''
          #!${pkgs.fish}/bin/fish
          cd /home/$USER/nixos/
          git add --all
          rsync -a --delete --info=progress2 --human-readable \
            --exclude result \
            --exclude target \
            --exclude wine \
            --exclude docs \
            ./ asus-private:/home/$USER/nixos/
          ssh -t asus-private "cd /home/\$USER/nixos && nh os switch -H asus --quiet --impure --keep-going . $argv"
          cd -
        '';

        nix-rebuild-pigman = pkgs.writeScriptBin "nix-rebuild-pigman" #fish
        ''
          #!${pkgs.fish}/bin/fish
          cd /home/$USER/nixos/
          git add --all
          mkdir -p "$HOME/.local/share/nix/gcroots"
          nh os switch -H pigman --target-host pigman \
            -o "$HOME/.local/share/nix/gcroots/pigman-last" \
            --quiet --impure --keep-going . $argv
          cd -
        '';

        nix-rebuild-proxy = pkgs.writeScriptBin "nix-rebuild-proxy" #fish
        ''
          #!${pkgs.fish}/bin/fish
          cd /home/$USER/nixos/
          git add --all
          mkdir -p "$HOME/.local/share/nix/gcroots"
          nh os switch -H proxy --target-host proxy \
            -o "$HOME/.local/share/nix/gcroots/proxy-last" \
            --quiet --impure --keep-going . $argv
          cd -
        '';

        nix-rebuild-proxy-private = pkgs.writeScriptBin "nix-rebuild-proxy-private" #fish
        ''
          #!${pkgs.fish}/bin/fish
          cd /home/$USER/nixos/
          git add --all
          mkdir -p "$HOME/.local/share/nix/gcroots"
          nh os switch -H proxy --target-host proxy-private \
            -o "$HOME/.local/share/nix/gcroots/proxy-last" \
            --quiet --impure --keep-going . $argv
          cd -
        '';

        nix-build-iso = pkgs.writeScriptBin "nix-build-iso" #fish
        ''
          #!${pkgs.fish}/bin/fish
          cd /home/$USER/nixos/
          git add --all
          nh os build-image --image-variant iso -H iso --impure --keep-going --builders "" .
          cd -
        '';

        nix-update = pkgs.writeScriptBin "nix-update" #fish
        ''
          #!${pkgs.fish}/bin/fish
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
        nix-rebuild-asus-private-remote
        nix-rebuild-pigman
        nix-rebuild-proxy
        nix-rebuild-proxy-private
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
