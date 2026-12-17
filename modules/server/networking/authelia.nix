{
  my.secrets.server = {
    "authelia_jwt_secret" = {
      bitwarden = { name = "Authelia"; field = "jwt_secret"; };
      owner = "root";
    };

    "authelia_storage_encryption_key" = {
      bitwarden = { name = "Authelia"; field = "storage_encryption_key"; };
      owner = "root";
    };

    "authelia_session_secret" = {
      bitwarden = { name = "Authelia"; field = "session_secret"; };
      owner = "root";
    };

    "authelia_mail_password" = {
      bitwarden = { name = "Authelia"; field = "mail_password"; };
      owner = "maddy";
    };

    "authelia_smtp_password" = {
      bitwarden = { name = "Authelia"; field = "mail_password"; };
      owner = "root";
    };

    "authelia_oidc_hmac_secret" = {
      bitwarden = { name = "Authelia"; field = "oidc_hmac_secret"; };
      owner = "root";
    };

    "authelia_oidc_issuer_private_key" = {
      bitwarden = { name = "Authelia"; field = "oidc_issuer_private_key"; };
      owner = "root";
      mode = "0400";
    };

    "lldap_authelia_bind_password" = {
      bitwarden = { name = "Authelia"; field = "password"; };
      owner = "root";
    };

    "authelia_oidc_immich_client_secret_hash" = {
      bitwarden = { name = "Authelia"; field = "oidc_immich_client_secret_hash"; };
      owner = "root";
    };
  };

  flake.modules.nixos.server = { config, lib, pkgs, ... }: {
    sops.templates."authelia.env" = {
      content = ''
        AUTHELIA_NOTIFIER_SMTP_PASSWORD=${config.sops.placeholder.authelia_smtp_password}
        OIDC_IMMICH_CLIENT_SECRET_HASH=${config.sops.placeholder.authelia_oidc_immich_client_secret_hash}
        LLDAP_BIND_PASSWORD=${config.sops.placeholder.lldap_authelia_bind_password}
      '';
      owner = "root";
      mode = "0400";
    };

    services.maddy = {
      ensureAccounts = [
        "authelia@${config.services.maddy.primaryDomain}"
      ];
      ensureCredentials = {
        "authelia@${config.services.maddy.primaryDomain}".passwordFile =
          config.my.secrets."authelia_mail_password".path;
      };
    };

    services.redis.servers."authelia" = {
      enable = true;
      bind = "127.0.0.1";
      port = 6380;
      openFirewall = false;
    };

    services.authelia.instances.main = {
      enable = true;

      secrets = {
        jwtSecretFile = config.my.secrets.authelia_jwt_secret.path;
        storageEncryptionKeyFile = config.my.secrets.authelia_storage_encryption_key.path;
        sessionSecretFile = config.my.secrets.authelia_session_secret.path;
        oidcHmacSecretFile = config.my.secrets.authelia_oidc_hmac_secret.path;
        oidcIssuerPrivateKeyFile = "/run/authelia/oidc.key";
      };

      environmentVariables.X_AUTHELIA_CONFIG_FILTERS = "template";

      settings = {
        theme = "dark";
        default_2fa_method = "";

        server = {
          address = "tcp://127.0.0.1:9091/";
        };

        log = {
          level = "info";
          format = "json";
        };

        totp = {
          disable = false;
          issuer = "stroby.org";
        };

        webauthn = {
          disable = false;
          display_name = "stroby.org";
        };

        authentication_backend.ldap = {
          implementation = "lldap";
          address = "ldap://127.0.0.1:3890";
          base_dn = "dc=stroby,dc=org";
          user = "uid=authelia,ou=people,dc=stroby,dc=org";
          password = "{{ env \"LLDAP_BIND_PASSWORD\" }}";
        };

        access_control = {
          default_policy = "one_factor";
          rules = [
            {
              domain = [ "auth.${config.my.domains.public}" ];
              policy = "bypass";
            }
          ];
        };

        session = {
          name = "authelia_session";
          same_site = "lax";
          expiration = "12h";
          inactivity = "1h";
          remember_me = "1M";
          redis = {
            host = "127.0.0.1";
            port = 6380;
          };
          cookies = [
            {
              domain = config.my.domains.public;
              authelia_url = "https://auth.${config.my.domains.public}";
            }
          ];
        };

        regulation = {
          max_retries = 5;
          find_time = "2m";
          ban_time = "5m";
        };

        storage.local.path = "/var/lib/authelia-main/db.sqlite3";

        notifier.smtp = {
          address = "127.0.0.1:587";
          username = "authelia@${config.services.maddy.primaryDomain}";
          sender = "Authelia <authelia@${config.services.maddy.primaryDomain}>";
          subject = "[Authelia] {title}";
          startup_check_address = "authelia@${config.services.maddy.primaryDomain}";
          tls = {
            server_name = config.services.maddy.primaryDomain;
            skip_verify = false;
          };
        };

        identity_providers.oidc = {
          authorization_policies.immich = {
            default_policy = "deny";
            rules = [
              {
                policy = "one_factor";
                subject = "group:immich";
              }
            ];
          };

          clients = [
            {
              client_id = "immich";
              client_name = "Immich";
              client_secret = "{{ env \"OIDC_IMMICH_CLIENT_SECRET_HASH\" }}";
              public = false;
              consent_mode = "implicit";
              require_pkce = true;
              pkce_challenge_method = "S256";
              redirect_uris = [
                "https://immich.${config.my.domains.public}/auth/login"
                "https://immich.${config.my.domains.public}/user-settings"
                "app.immich:///oauth-callback"
              ];
              scopes = [ "openid" "profile" "email" ];
              response_types = [ "code" ];
              grant_types = [ "authorization_code" ];
              authorization_policy = "immich";
              id_token_signed_response_alg = "RS256";
              userinfo_signed_response_alg = "RS256";
              token_endpoint_auth_method = "client_secret_post";
            }
          ];
        };
      };
    };

    systemd.services.authelia-oidc-key = {
      description = "Decode Authelia OIDC issuer private key";
      before = [ "authelia-main.service" ];
      serviceConfig.Type = "oneshot";
      script = ''
        ${pkgs.coreutils}/bin/install -d -m 0700 /run/authelia
        ${pkgs.coreutils}/bin/base64 -d ${config.my.secrets.authelia_oidc_issuer_private_key.path} > /run/authelia/oidc.key
        ${pkgs.coreutils}/bin/chmod 0400 /run/authelia/oidc.key
      '';
    };

    systemd.services.authelia-main = {
      after = [ "redis-authelia.service" "maddy.service" "lldap.service" "authelia-oidc-key.service" ];
      wants = [ "redis-authelia.service" "maddy.service" ];
      requires = [ "lldap.service" "authelia-oidc-key.service" ];
      serviceConfig.EnvironmentFile = config.sops.templates."authelia.env".path;
    };

    my.web_services."auth" = {
      domains = "public";
      root = {
        proxyPass = "http://127.0.0.1:9091";
      };
    };

    networking.extraHosts = "127.0.0.1 auth.${config.my.domains.public}";

    preservation.preserveAt."/persistent".directories = [
      {
        directory = "/var/lib/authelia-main";
        user = "authelia-main";
        group = "authelia-main";
        mode = "0700";
      }
    ];
  };
}
