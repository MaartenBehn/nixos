{ config, lib, ... }: let 
  global_config = config;

  options = lib.types.submodule ({ name, ... }: {
    options = {
      bitwarden = {
        name = lib.mkOption {
          type = lib.types.str;
          default = name;
        };

        field = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
        }; 
      };

      description = lib.mkOption {
        type = lib.types.str;
        default = name;
      };

      owner = lib.mkOption {
        type = lib.types.str;
      };

      path = lib.mkOption {
        type = lib.types.str;
        default = "/run/secrets/${name}";
      };

      mode = lib.mkOption {
        type = lib.types.str;
        default = "0400";
      };

      neededForUsers = lib.mkOption {
        type = lib.types.bool;
        default = false;
      }; 

    };
  });

in {
  options.my.secrets = lib.mkOption {
    type = lib.types.attrsOf (lib.types.attrsOf options);
    default = {};  
  };

  config.flake.modules.nixos.core = { lib, pkgs, config, ... }: 
    let
      hostUsername = config.my.username or "root";

      resolveOwner = owner: if owner != "<username>" then owner else hostUsername;
      resolvePath = path: builtins.replaceStrings [ "<username>" ] [ hostUsername ] path;

      all_secrets = lib.mergeAttrsList (lib.attrValues global_config.my.secrets);

      secretspec_secrets = {
        project = {
          name = "nixos";
          revision = "1.0";
        };

        profiles.default = lib.mapAttrs (name: value: {
          inherit (value) description;
          required = true;
          ref = {
            item = value.bitwarden.name; 
          } // lib.optionalAttrs (value.bitwarden.field != null) {
              field = value.bitwarden.field;
            };

        }) all_secrets;
      };

      secretspec_config = (pkgs.formats.toml { }).generate "secretspec.toml" secretspec_secrets;
    in
      {

    options.my.secrets = lib.mkOption {
      type = lib.types.attrsOf options; 
    };

    options.my.secretspecConfigFile = lib.mkOption {
      type = lib.types.package;
      default = secretspec_config;
      readOnly = true;
      description = "Generated secretspec config describing all declared secrets.";
    };

    config = {
      my.secrets = lib.mergeAttrsList 
        (builtins.map (name: global_config.my.secrets.${name} or {}) global_config.my.hosts.${config.my.host}.modules);

      sops.secrets = lib.mapAttrs (name: value: {
        owner = resolveOwner value.owner;
        path = resolvePath value.path;
        inherit (value) mode;
        inherit (value) neededForUsers;
        sopsFile = ../../../.sops.secretspec.yaml;
      }) config.my.secrets;

      systemd.tmpfiles.settings."10-secrets" =
        lib.mergeAttrsList (lib.mapAttrsToList
          (name: value:
            let dir = builtins.dirOf (resolvePath value.path); in {
              ${dir}.d = {
                user = resolveOwner value.owner;
                mode = if lib.hasPrefix "/etc/" dir then "0755" else "0700";
              };
            })
          (lib.filterAttrs
            (name: value: resolvePath value.path != "/run/secrets/${name}")
            config.my.secrets));

      environment.systemPackages = [(pkgs.writeScriptBin "secrets-build" #fish
      ''
        #!${pkgs.fish}/bin/fish
        set SOPS_TARGET_FILE $argv[1]
        test -n "$SOPS_TARGET_FILE"; or set SOPS_TARGET_FILE .sops.secretspec.yaml
        set TMP_JSON (mktemp --suffix=.json)
        if set -q XDG_RUNTIME_DIR
          set SESSION_FILE "$XDG_RUNTIME_DIR/secrets-build.session"
        else
          set SESSION_FILE "/tmp/secrets-build-$USER.session"
        end

        cd ~/nixos
        function cleanup
          cd - >/dev/null; or true
          rm -f "$TMP_JSON"
        end
        trap cleanup EXIT

        function unlock_bw
          echo "==> Unlocking bitwarden"
          set -gx BW_SESSION (bw unlock --raw)
          if test -z "$BW_SESSION"
            echo "Error: Failed to unlock bitwarden." >&2
            exit 1
          end
          printf '%s' "$BW_SESSION" > "$SESSION_FILE"
          chmod 600 "$SESSION_FILE"
        end

        echo "==> Evaluating current secretspec config"
        set -l config_file (nix build --no-link --print-out-paths ".#nixosConfigurations.${config.my.host}.config.my.secretspecConfigFile")
        if test $status -ne 0; or test -z "$config_file"
          echo "Error: Failed to evaluate current secretspec config." >&2
          exit 1
        end

        if test -z "$BW_SESSION"; and test -r "$SESSION_FILE"
          set -gx BW_SESSION (cat "$SESSION_FILE")
        end

        if test -z "$BW_SESSION"
          unlock_bw
        end

        echo "==> Syncing bitwarden"
        if not bw sync
          rm -f "$SESSION_FILE"
          set -e BW_SESSION
          unlock_bw
          if not bw sync
            echo "Error: Failed to sync bitwarden." >&2
            exit 1
          end
        end
        
        echo "==> Fetching secrets"
        if not secretspec export --file "$config_file" --format json > "$TMP_JSON"
          echo "Error: Failed to export secrets from secretspec." >&2
          exit 1
        end

        if not test -s "$TMP_JSON"
          echo "Error: Received empty output from secretspec." >&2
          exit 1
        end

        echo "==> Writing secrets"

        sops --encrypt \
        --input-type json \
        --output-type yaml \
        "$TMP_JSON" > "$SOPS_TARGET_FILE"

        chmod 600 "$SOPS_TARGET_FILE"
        echo "==> Done"
        '')
      ];    };
  };
}
