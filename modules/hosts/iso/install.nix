{
  flake.modules.homeManager.iso = { pkgs, ... }: {
    home.packages = with pkgs; [
      (pkgs.writeShellScriptBin "nix-install" ''
        set -euo pipefail

        HOST="''${1:-}"
        FLAKE_DIR="''${2:-/root/nixos}"

        if [ -z "$HOST" ]; then
          echo "Usage: nix-install <hostname> [flake dir]"
          echo "Example: secrets-key-fetch pigman /root/nixos"
          exit 1
        fi

        if [ ! -d "$FLAKE_DIR" ] || [ ! -f "$FLAKE_DIR/flake.nix" ]; then
          echo "Error: Flake directory not found at '$FLAKE_DIR'" >&2
          exit 1
        fi

        echo "==> Target host: $HOST"
        echo "==> Flake path:  $FLAKE_DIR"
        read -r -p "This will DESTROY data on disks defined for '$HOST'. Continue? [y/N] " reply
        if [[ ! "$reply" =~ ^[Yy]$ ]]; then
          echo "Aborted."
          exit 1
        fi

        echo "==> Running disko (destroy,format,mount) for '$HOST'..."
        nix --experimental-features "nix-command flakes" run github:nix-community/disko/latest -- \
          --mode destroy,format,mount \
          --flake "${FLAKE_DIR}#${HOST}"
        
        echo "==> Installing NixOS for '${FLAKE_DIR}#${HOST}'..."
        nixos-install --root /mnt --flake "${FLAKE_DIR}#${HOST}"

        echo "==> Done."
      '')
    ];  
  };
}
