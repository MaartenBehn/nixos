{
  flake.modules.nixos.server = { config, lib, pkgs, ... }: let
    inherit (lib) mkOption types;

    hashType = types.submodule ({ name, ... }: {
      options = {
        secretPath = mkOption {
          type = types.str;
          description = "Path to the plaintext OIDC client secret.";
        };

        env = mkOption {
          type = types.str;
          default = "OIDC_${lib.toUpper name}_CLIENT_SECRET_HASH";
          defaultText = lib.literalExpression ''"OIDC_<NAME>_CLIENT_SECRET_HASH"'';
          description = "Environment variable Authelia reads the derived hash from.";
        };
      };
    });

    names = lib.attrNames config.my.authelia.oidcClientHashes;

    mkService = name: cfg: let
      envFile = "/run/authelia/oidc-${name}.env";

      script = pkgs.writeScriptBin "authelia-oidc-hash-${name}" #fish
        ''
        #!${pkgs.fish}/bin/fish
        set -l secret (${pkgs.coreutils}/bin/cat ${lib.escapeShellArg cfg.secretPath} | string trim)
        set -l hash (${lib.getExe' pkgs.authelia "authelia"} crypto hash generate pbkdf2 --no-confirm --password "$secret" | string replace -r '^Digest: ' "")
        ${pkgs.coreutils}/bin/install -d -m 0700 /run/authelia
        umask 077
        printf '%s=%s\n' ${lib.escapeShellArg cfg.env} "$hash" > ${envFile}
        '';
    in lib.nameValuePair "authelia-oidc-hash-${name}" {
      description = "Derive Authelia OIDC client secret hash for ${name}";
      wantedBy = [ "authelia-main.service" ];
      before = [ "authelia-main.service" ];
      after = [ "sops-install-secrets.service" ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
      };
      script = lib.getExe script;
    };
  in {
    options.my.authelia.oidcClientHashes = mkOption {
      type = types.attrsOf (types.coercedTo types.str
        (secretPath: { inherit secretPath; })
        hashType);
      default = { };
      description = ''
        OIDC clients whose Authelia client secret hash is derived at runtime
        from the plaintext client secret. Keyed by client name; the value is
        either the secret path or an attrset with `secretPath` and `env`.
      '';
      example = lib.literalExpression ''
        {
          immich = config.my.secrets.immich_oidc_client_secret.path;
        }
      '';
    };

    config = lib.mkIf (config.my.authelia.oidcClientHashes != { }) {
      systemd.services =
        lib.listToAttrs (lib.mapAttrsToList mkService config.my.authelia.oidcClientHashes)
        // {
          authelia-main = {
            after = map (name: "authelia-oidc-hash-${name}.service") names;
            requires = map (name: "authelia-oidc-hash-${name}.service") names;
            serviceConfig.EnvironmentFile = map (name: "/run/authelia/oidc-${name}.env") names;
          };
        };
    };
  };
}
