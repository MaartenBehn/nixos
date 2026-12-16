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
    in
      {

    options.my.secrets = lib.mkOption {
      type = lib.types.attrsOf options; 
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

      environment.systemPackages = let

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

      in [(pkgs.writeScriptBin "secrets-build" #fish
      ''
        #!${pkgs.fish}/bin/fish
        set SOPS_TARGET_FILE $argv[1]
        test -n "$SOPS_TARGET_FILE"; or set SOPS_TARGET_FILE .sops.secretspec.yaml
        set TMP_JSON (mktemp --suffix=.json)

        cd ~/nixos
        function cleanup
          cd - >/dev/null; or true
          rm -f "$TMP_JSON"
        end
        trap cleanup EXIT

        if test -z "$BW_SESSION"
          echo "==> Unlocking bitwarden"
          set -gx BW_SESSION (bw unlock --raw)
        end

        echo "==> Syncing bitwarden"
        bw sync

        echo "==> Fetching secrets"
        if not secretspec export --file ${secretspec_config} --format json > "$TMP_JSON"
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
