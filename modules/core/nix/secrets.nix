{ inputs, ... }: {

  flake-file.inputs.sops-nix = {
    url = "github:Mic92/sops-nix";
    inputs.nixpkgs.follows = "nixpkgs";
  };

  flake.modules.nixos.core = { config, ... }: {
    imports = [ 
      inputs.sops-nix.nixosModules.sops
    ];

    sops.defaultSopsFile = ../../../.sops.secretspec.yaml;
    sops.defaultSopsFormat = "yaml";

    sops.age.sshKeyPaths = [];
    sops.age.keyFile = if config.preservation.enable then "/persistent/var/lib/sops-nix/key.txt" else "/var/lib/sops-nix/key.txt";

    preservation.preserveAt."/persistent".files = [{
      file = "/var/lib/sops-nix/key.txt";
      inInitrd = true;
      mode = "0400";
    }];
  };

  flake.modules.homeManager.core = { pkgs, config, ... }: {
    home.packages = with pkgs; [
      secretspec
      bitwarden-cli
      age
      ssh-to-age
      jq

      (pkgs.writeScriptBin "secrets-key-fetch" #fish
        ''
        #!${pkgs.fish}/bin/fish

        set HOST ""
        set TARGET_FILE "/var/lib/sops-nix/key.txt"
        if set -q argv[1]
          set HOST $argv[1]
        end
        if set -q argv[2]
          set TARGET_FILE $argv[2]
        end

        if test -z "$HOST"
          echo "Usage: secrets-key-fetch <hostname> [target_file]"
          echo "Example: secrets-key-fetch pigman /tmp/extra-files/var/lib/sops-nix/key.txt"
          exit 1
        end

        set ITEM_NAME "sops $HOST"

        echo "==> Ensuring Bitwarden CLI is unlocked and synced"
        if not bw unlock --check >/dev/null 2>&1
          echo "Please unlock Bitwarden:"
          set -gx BW_SESSION (bw unlock --raw)
        end

        bw sync

        echo "==> Fetching age key for '$ITEM_NAME' from Bitwarden"
        set ITEM_JSON (bw list items --search "$ITEM_NAME" | jq -ce --arg name "$ITEM_NAME" 'map(select(.name == $name)) | first')

        if not set -q ITEM_JSON[1]; or test "$ITEM_JSON" = "null"
          echo "Error: Bitwarden item '$ITEM_NAME' not found." >&2
          exit 1
        end

        set AGE_KEY (echo "$ITEM_JSON" | jq -r '
          (
            .fields[]?
            | select(.name == "private_key")
            | .value
          ) // .notes // empty
        ' | grep -E '^AGE-SECRET-KEY-' | head -n1)

        if not set -q AGE_KEY[1]
          echo "Error: No AGE-SECRET-KEY found in custom fields or notes of '$ITEM_NAME'." >&2
          exit 1
        end

        sudo mkdir -p (dirname "$TARGET_FILE")
        sudo printf '%s\\n' "$AGE_KEY" | sudo tee "$TARGET_FILE" >/dev/null
        sudo chmod 0400 "$TARGET_FILE"

        echo "==> Age key written to $TARGET_FILE"
        echo "==> Public recipient:"
        sudo age-keygen -y "$TARGET_FILE"
      '')
    ];

    home.file = {  
      "/home/${config.my.username}/.config/secretspec/config.toml" = { 
        force = true;
        text = ''
          [defaults]
          provider = "bw"
          profile = "default"
        ''; 
        executable = false; 
      };
    };
  };
}
