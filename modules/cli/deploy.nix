{
  flake.modules.homeManager.cli = { pkgs, ... }: {
    home.packages = with pkgs; [
      (writeScriptBin "deploy-anywhere" #fish
      ''
        #!${pkgs.fish}/bin/fish
        # Deploy a host remotely with nixos-anywhere, replicating the steps of
        # modules/hosts/iso/install.nix (disko, sops key, machine-id, install).
        #
        # Usage: deploy-anywhere [host] [target-host] [flake-dir]
        #
        # Environment overrides: HOST, TARGET_HOST, FLAKE_DIR, SOPS_KEY_SRC,
        # SSH_IDENTITY, SSH_PORT, COPY_HOST_KEYS=1

        # Capture env overrides before defining locals with the same names.
        set -l env_HOST ""
        if set -q HOST; set env_HOST $HOST; end
        set -l env_TARGET_HOST ""
        if set -q TARGET_HOST; set env_TARGET_HOST $TARGET_HOST; end
        set -l env_FLAKE_DIR ""
        if set -q FLAKE_DIR; set env_FLAKE_DIR $FLAKE_DIR; end
        set -l env_SOPS_KEY_SRC ""
        if set -q SOPS_KEY_SRC; set env_SOPS_KEY_SRC $SOPS_KEY_SRC; end

        set -l HOST proxy
        if set -q argv[1]
            set HOST $argv[1]
        else if test -n "$env_HOST"
            set HOST $env_HOST
        end
        set -l TARGET_HOST root@138.199.203.38
        if set -q argv[2]
            set TARGET_HOST $argv[2]
        else if test -n "$env_TARGET_HOST"
            set TARGET_HOST $env_TARGET_HOST
        end
        set -l FLAKE_DIR /root/nixos
        if set -q argv[3]
            set FLAKE_DIR $argv[3]
        else if test -n "$env_FLAKE_DIR"
            set FLAKE_DIR $env_FLAKE_DIR
        end

        set -l SOPS_KEY_SRC /run/secrets/"$HOST"_sops_key
        if test -n "$env_SOPS_KEY_SRC"; set SOPS_KEY_SRC $env_SOPS_KEY_SRC; end

        if not test -f "$FLAKE_DIR/flake.nix"
            echo "Error: flake not found at '$FLAKE_DIR'" >&2
            exit 1
        end

        echo "==> Target host: $HOST"
        echo "==> SSH target:  $TARGET_HOST"
        echo "==> Flake path:  $FLAKE_DIR"

        set -l TMPDIR (mktemp -d)
        set -l EXTRA $TMPDIR/extra-files
        set -l KEY_DEST $EXTRA/persistent/var/lib/sops-nix/key.txt
        mkdir -p (dirname $KEY_DEST) $EXTRA/persistent/etc

        echo "==> Preparing sops age key"
        if test -f "$SOPS_KEY_SRC"
            cp "$SOPS_KEY_SRC" "$KEY_DEST"
        else if type -q secrets-key-fetch
            secrets-key-fetch "$HOST" "$KEY_DEST"
        else
            echo "Error: sops key not found at '$SOPS_KEY_SRC' and 'secrets-key-fetch' is unavailable." >&2
            echo "       Set SOPS_KEY_SRC to the host's AGE secret key file." >&2
            rm -rf $TMPDIR
            exit 1
        end
        # secrets-key-fetch writes via sudo (root-owned); nixos-anywhere's tar
        # runs as the invoking user, so make sure it can read the key.
        if test (stat -c %u "$KEY_DEST") -ne (id -u)
            echo "==> Taking ownership of staged sops key"
            sudo chown (id -u):(id -g) "$KEY_DEST"
        end
        chmod 0400 "$KEY_DEST"

        echo "==> Creating machine-id"
        if type -q systemd-machine-id-setup
            systemd-machine-id-setup --root="$EXTRA/persistent"
        else
            cat /proc/sys/kernel/random/uuid | tr -d '-' > "$EXTRA/persistent/etc/machine-id"
        end
        chmod 0444 "$EXTRA/persistent/etc/machine-id"

        set -l extra_args
        if set -q SSH_IDENTITY; set -a extra_args -i $SSH_IDENTITY; end
        if set -q SSH_PORT; set -a extra_args -p $SSH_PORT; end
        if test "$COPY_HOST_KEYS" = "1"; set -a extra_args --copy-host-keys; end

        echo "==> Running nixos-anywhere (kexec, disko, install, reboot)"
        nix --extra-experimental-features "nix-command flakes" run github:nix-community/nixos-anywhere -- \
            --flake "$FLAKE_DIR#$HOST" \
            --target-host "$TARGET_HOST" \
            --extra-files "$EXTRA" \
            $extra_args
        set -l rc $status

        rm -rf $TMPDIR
        test $rc -eq 0; or exit $rc

        echo "==> Done."
      '')
    ];
  };
}
