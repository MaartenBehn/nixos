{
  my.secrets.server = {
    "nextcloud_admin_password" = { 
      bitwarden = { name = "NextCloud"; field = "password"; };
      owner = "nextcloud";  
    };

    "nextcloud_oidc_client_secret" = {
      bitwarden = { name = "NextCloud"; field = "oidc_client_secret"; };
      owner = "nextcloud";
    };

    "nextcloud_lldap_bind_password" = {
      bitwarden = { name = "NextCloud"; field = "lldap_password"; };
      owner = "nextcloud";
    };
  };

  flake.modules.nixos.server = { pkgs, config, lib, ... }: 
  let 
    cloud_domain = "cloud.stroby.org";

    oidcProviderScript = pkgs.writeScriptBin "nextcloud-oidc-provider" #fish
      ''
      #!${pkgs.fish}/bin/fish
      ${lib.getExe config.services.nextcloud.occ} user_oidc:provider authelia \
        --clientid=nextcloud \
        --clientsecret-file=${config.my.secrets.nextcloud_oidc_client_secret.path} \
        --discoveryuri=https://auth.${config.my.domains.public}/.well-known/openid-configuration \
        --scope="openid profile email groups" \
        --unique-uid=0 \
        --mapping-uid=preferred_username \
        --mapping-display-name=name \
        --mapping-email=email
      '';

    ldapConfigScript = pkgs.writeScriptBin "nextcloud-ldap-config" #fish
      ''
      #!${pkgs.fish}/bin/fish
      set -l occ ${lib.getExe config.services.nextcloud.occ}
      set -l config_id s01
      set -l base_dn "dc=stroby,dc=org"
      set -l users_dn "ou=people,$base_dn"
      set -l groups_dn "ou=groups,$base_dn"
      set -l nextcloud_group_dn "cn=nextcloud,$groups_dn"
      set -l bind_pw (${pkgs.coreutils}/bin/cat ${config.my.secrets.nextcloud_lldap_bind_password.path} | string trim)

      $occ app:enable user_ldap >/dev/null 2>&1; or true

      if not $occ ldap:show-config $config_id >/dev/null 2>&1
          $occ ldap:create-empty-config --only-print-prefix >/dev/null
      end

      $occ ldap:set-config $config_id ldapHost 127.0.0.1
      $occ ldap:set-config $config_id ldapPort 3890
      $occ ldap:set-config $config_id ldapBase $base_dn
      $occ ldap:set-config $config_id ldapBaseUsers $users_dn
      $occ ldap:set-config $config_id ldapBaseGroups $groups_dn
      $occ ldap:set-config $config_id ldapAgentName "uid=nextcloud,$users_dn"
      $occ ldap:set-config $config_id ldapAgentPassword $bind_pw
      $occ ldap:set-config $config_id ldapTLS 0
      $occ ldap:set-config $config_id ldapUserDisplayName displayname
      $occ ldap:set-config $config_id ldapUserDisplayName2 uid
      $occ ldap:set-config $config_id ldapUserAvatarRule default
      $occ ldap:set-config $config_id ldapUserFilterObjectclass inetOrgPerson
      $occ ldap:set-config $config_id ldapUserFilter "(&(objectClass=person)(memberOf=$nextcloud_group_dn))"
      $occ ldap:set-config $config_id ldapUserFilterMode 1
      $occ ldap:set-config $config_id ldapGroupFilter "(objectClass=nextcloudNoGroups)"
      $occ ldap:set-config $config_id ldapGroupFilterMode 1
      $occ ldap:set-config $config_id ldapGroupDisplayName cn
      $occ ldap:set-config $config_id ldapGroupMemberAssocAttr member
      $occ ldap:set-config $config_id ldapLoginFilter "(&(objectClass=person)(uid=%uid))"
      $occ ldap:set-config $config_id ldapLoginFilterMode 1
      $occ ldap:set-config $config_id ldapLoginFilterUsername 1
      $occ ldap:set-config $config_id ldapLoginFilterEmail 0
      $occ ldap:set-config $config_id ldapEmailAttribute mail
      $occ ldap:set-config $config_id ldapAttributesForUserSearch "uid;displayname;mail;cn"
      $occ ldap:set-config $config_id ldapAttributesForGroupSearch cn
      $occ ldap:set-config $config_id ldapExpertUsernameAttr uid
      $occ ldap:set-config $config_id ldapExpertUUIDUserAttr entryUUID
      $occ ldap:set-config $config_id ldapExpertUUIDGroupAttr entryUUID
      $occ ldap:set-config $config_id ldapNestedGroups 0
      $occ ldap:set-config $config_id ldapConfigurationActive 1
      '';
  in {
    my.authelia.oidcClientHashes.nextcloud =
      config.my.secrets.nextcloud_oidc_client_secret.path;

    services.authelia.instances.main.settings.identity_providers.oidc = {
      authorization_policies.nextcloud = {
        default_policy = "deny";
        rules = [
          {
            policy = "one_factor";
            subject = "group:nextcloud";
          }
        ];
      };

      clients = [
        {
          client_id = "nextcloud";
          client_name = "Nextcloud";
          client_secret = "{{ env \"OIDC_NEXTCLOUD_CLIENT_SECRET_HASH\" }}";
          public = false;
          consent_mode = "implicit";
          require_pkce = true;
          pkce_challenge_method = "S256";
          redirect_uris = [
            "https://${cloud_domain}/apps/user_oidc/code"
          ];
          scopes = [ "openid" "profile" "email" "groups" ];
          response_types = [ "code" ];
          grant_types = [ "authorization_code" ];
          authorization_policy = "nextcloud";
          id_token_signed_response_alg = "RS256";
          userinfo_signed_response_alg = "RS256";
          token_endpoint_auth_method = "client_secret_post";
        }
      ];
    };

    systemd.services.nextcloud-oidc = {
      description = "Configure Nextcloud OIDC provider";
      wantedBy = [ "multi-user.target" ];
      after = [ "nextcloud-setup.service" "sops-install-secrets.service" ];
      requires = [ "nextcloud-setup.service" ];
      serviceConfig = {
        Type = "oneshot";
        User = "nextcloud";
        RemainAfterExit = true;
      };
      script = lib.getExe oidcProviderScript;
    };

    systemd.services.nextcloud-ldap = {
      description = "Configure Nextcloud LLDAP connection";
      wantedBy = [ "multi-user.target" ];
      after = [ "nextcloud-setup.service" "sops-install-secrets.service" "lldap.service" ];
      requires = [ "nextcloud-setup.service" ];
      serviceConfig = {
        Type = "oneshot";
        User = "nextcloud";
        RemainAfterExit = true;
      };
      script = lib.getExe ldapConfigScript;
    };
    
    users.groups.notes.members = [ "nextcloud" "www-data" ];

    services.nextcloud = {
      enable = true;
      package = pkgs.nextcloud35;

      database.createLocally = true;
      configureRedis = true;
      maxUploadSize = "16G";

      autoUpdateApps.enable = true;
      extraAppsEnable = true;
      appstoreEnable = true;
      extraApps = {
        inherit (pkgs.nextcloud35Packages.apps) user_oidc;
      };

      settings = {
        overwriteprotocol = "https";
        default_phone_region = "DE";
        allow_local_remote_servers = true;

        user_oidc = {
          login_label = "Single Sign On";
        };
      };

      config = {
        dbtype = "pgsql";
        adminuser = "admin";
        adminpassFile = config.my.secrets."nextcloud_admin_password".path;
      };

      hostName = cloud_domain;
    };

    services.postgresql.ensureUsers = [ 
      { 
        name = "nextcloud";
        ensureDBOwnership = true;
      }
    ];

    services.redis.servers."nextcloud" = {
      bind = "127.0.0.1";
      openFirewall = false;
    };

    services.nginx.virtualHosts = {
      "${cloud_domain}" = {
        forceSSL = true;
        useACMEHost = config.my.domains.public;
        listenAddresses = [ "0.0.0.0" "10.1.0.2" "10.2.0.1" "[::]" "[fd00:11::2]" "[fd00:12::1]" ];
      };
    };

    my.backups.nextcloud = {
      paths = [ "/var/lib/nextcloud" ];
      group = "nextcloud";
      exclude = [ "*/.rnd" ];
      prune.keep = {
        last = 6;
      };
      repos.fritz_behns = {
        externalPath = "/volume1/BackUp/asus_server/nextcloud";
        startAt = "Sat 04:15";
      };
    };
    preservation.preserveAt."/persistent".directories = [
      {
        directory = "/var/lib/nextcloud";
        user = "nextcloud";
        group = "nextcloud";
        mode = "0700";
      }
      {
        directory = "/var/lib/redis-nextcloud";
        user = "nextcloud";
        group = "nextcloud";
        mode = "0700";
      }
    ];
  };
}
