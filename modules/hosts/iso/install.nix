{
  flake.modules.homeManager.iso = { pkgs, ... }: {
    home.packages = [
      (pkgs.writeScriptBin "nix-install" #fish
      ''
        #!${pkgs.fish}/bin/fish

        set -l HOST ""
        if set -q argv[1]
          set HOST $argv[1]
        end
        set -l FLAKE_DIR /root/nixos
        if set -q argv[2]
          set FLAKE_DIR $argv[2]
        end

        if test -z "$HOST"
          echo "Usage: nix-install <hostname> [flake dir]"
          exit 1
        end

        if not test -d "$FLAKE_DIR"; or not test -f "$FLAKE_DIR/flake.nix"
          echo "Error: Flake directory not found at '$FLAKE_DIR'" >&2
          exit 1
        end

        echo "==> Target host: $HOST"
        echo "==> Flake path:  $FLAKE_DIR"
        
        echo "==> Running disko (destroy,format,mount) for '$HOST'..."
        nix --experimental-features "nix-command flakes" run github:nix-community/disko/latest -- \
          --mode destroy,format,mount \
          --flake "$FLAKE_DIR#$HOST"

        if test -d /mnt/persistent
          echo "==> Copying sops key"
          secrets-key-copy $HOST /mnt/persistent/var/lib/sops-nix/key.txt
          
          echo "==> Create machine-id"
          install -d -m 0755 /mnt/persistent /mnt/persistent/etc
          systemd-machine-id-setup --root="/mnt/persistent"
          chmod 0444 /mnt/persistent/etc/machine-id
        else
          echo "==> Copying sops key"
          secrets-key-copy $HOST /mnt/var/lib/sops-nix/key.txt
        end

        echo "==> Installing NixOS for $FLAKE_DIR#$HOST..."
        nixos-install --no-root-passwd --root /mnt --flake "$FLAKE_DIR#$HOST"

        echo "==> Done."
      '')
    ];  
  };
}
