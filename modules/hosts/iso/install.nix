{
  flake.modules.homeManager.iso = { pkgs, ... }: {
    home.packages = [
      (pkgs.writeShellScriptBin "nix-install" ''
        set -euo pipefail

        HOST="''${1:-}"
        FLAKE_DIR="''${2:-/root/nixos}"

        if [ -z "$HOST" ]; then
          echo "Usage: nix-install <hostname> [flake dir]"
          exit 1
        fi

        if [ ! -d "$FLAKE_DIR" ] || [ ! -f "$FLAKE_DIR/flake.nix" ]; then
          echo "Error: Flake directory not found at '$FLAKE_DIR'" >&2
          exit 1
        fi

        echo "==> Target host: $HOST"
        echo "==> Flake path:  $FLAKE_DIR"
        
        echo "==> Running disko (destroy,format,mount) for '$HOST'..."
        nix --experimental-features "nix-command flakes" run github:nix-community/disko/latest -- \
          --mode destroy,format,mount \
          --flake "''${FLAKE_DIR}#''${HOST}"

        if [ -d /mnt/persistent ]; then
          echo "==> Copying sops key"
          secrets-key-copy ''${HOST} /mnt/persistent/var/lib/sops-nix/key.txt
          
          echo "==> Create machine-id"
          mkdir -p /mnt/persistent/etc
          systemd-machine-id-setup --root="/mnt/persistent"
          chmod 0444 /mnt/persistent/etc/machine-id
        else
          echo "==> Copying sops key"
          secrets-key-copy ''${HOST} /mnt/var/lib/sops-nix/key.txt
        fi

        echo "==> Installing NixOS for ''${FLAKE_DIR}#''${HOST}..."
        nixos-install --no-root-passwd --root /mnt --flake "''${FLAKE_DIR}#''${HOST}"

        echo "==> Done."
      '')
    ];  
  };
}
