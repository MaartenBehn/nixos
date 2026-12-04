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

        echo "==> Pushing sops key"
        secrets-key-fetch ''${HOST} /mnt/var/lib/sops-nix/key.txt 
        
        echo "==> Installing NixOS for ''${FLAKE_DIR}#''${HOST}..."
        nixos-install --root /mnt --flake "''${FLAKE_DIR}#''${HOST}"

        echo "==> Done."
      '')
    ];  
  };
}
