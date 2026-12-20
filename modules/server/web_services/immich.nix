{
  my.secrets.server = { 
    immich_mail_pw = { 
      bitwarden = { name = "Immich"; field = "mail_password"; };
      owner = "maddy"; 
    };

    immich_oidc_client_secret = {
      bitwarden = { name = "Immich"; field = "oidc_client_secret"; };
      owner = "root";
    };

    authelia_oidc_immich_client_secret_hash = {
      bitwarden = { name = "Immich"; field = "oidc_client_secret_hash"; };
      owner = "root";
    };
  };
 

  flake.modules.nixos.server = { config, lib, pkgs, ... }: {
    sops.templates."authelia_immich.env" = {
      content = ''
        OIDC_IMMICH_CLIENT_SECRET_HASH=${config.sops.placeholder.authelia_oidc_immich_client_secret_hash}
      '';
      owner = "root";
      mode = "0400";
    };

    systemd.services.authelia-main.serviceConfig.EnvironmentFile = [
      config.sops.templates."authelia_immich.env".path
    ];

    services.authelia.instances.main.settings.identity_providers.oidc = {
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

    services.maddy = {
      ensureAccounts = [
        "immich@${config.services.maddy.primaryDomain}"
      ];
      ensureCredentials = {
        "immich@${config.services.maddy.primaryDomain}".passwordFile = config.my.secrets.immich_mail_pw.path;
      };
    };

    services.postgresql.ensureUsers = [ 
      { 
        name = "immich";
        ensureDBOwnership = true;
      }
    ];

    environment.systemPackages = with pkgs; [
      immich-cli
    ]; 

    services.immich = {
      enable = true;
      port = 2283;

      settings = {
        server.externalDomain = "https://immich.${config.my.domains.public}";

        oauth = {
          enabled = true;
          issuerUrl = "https://auth.${config.my.domains.public}";
          clientId = "immich";
          clientSecret._secret = config.my.secrets.immich_oidc_client_secret.path;
          scope = "openid email profile";
          signingAlgorithm = "RS256";
          profileSigningAlgorithm = "RS256";
          storageLabelClaim = "preferred_username";
          roleClaim = "immich_role";
          storageQuotaClaim = "immich_quota";
          defaultStorageQuota = null;
          buttonText = "Sign in with Authelia";
          autoRegister = true;
          autoLaunch = true;
          tokenEndpointAuthMethod = "client_secret_post";
          timeout = 30000;
        };

        passwordLogin.enabled = false;
      };
    };

    # immich actually runs in immich-server, not the "immich" wrapper unit.
    systemd.services.immich-server.serviceConfig.UMask = lib.mkForce "0027";

    # hardware acceleration 
    services.immich.accelerationDevices = null;
    users.users.immich.extraGroups = [ "video" "render" ];
    hardware.graphics.enable = true;

    my.web_services."immich" = {
      domains = "all";
      root = {
        proxyPass = "http://[::1]:${toString config.services.immich.port}";
        proxyWebsockets = true;
        recommendedProxySettings = true;
        extraConfig = ''
        client_max_body_size 50000M;
        proxy_read_timeout   600s;
        proxy_send_timeout   600s;
        send_timeout         600s;
        '';    
      };
    };

    services.redis.servers."immich" = {
      bind = "127.0.0.1";
      openFirewall = false;
    };

    my.backups.immich = {
      paths = [ "/var/lib/immich" ];
      group = "immich";
      repos.fritz_behns = {
        externalPath = "/volume1/BackUp/asus_server/immich";
        startAt = "Sat 04:00";
      };
    };
    preservation.preserveAt."/persistent".directories = [
      {
        directory = "/var/lib/immich";
        user = "immich";
        group = "immich";
        mode = "0750";
      }
      {
        directory = "/var/lib/redis-immich";
        user = "redis-immich";
        group = "redis-immich";
        mode = "0700";
      }
    ];
  };
}
