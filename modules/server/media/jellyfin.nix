{
  my.secrets.server = {
    "jellyfin_oidc_client_secret" = {
      bitwarden = { name = "Jellyfin"; field = "oidc_client_secret"; };
      owner = "root";
    };

    "jellyfin_lldap_bind_password" = {
      bitwarden = { name = "Jellyfin"; field = "lldap_password"; };
      owner = "root";
    };

    "jellyfin_seerrfin_api_key" = {
      bitwarden = { name = "Jellyfin"; field = "seerrfin_api_key"; };
      owner = "root";
    };
  };

  flake.modules.nixos.server = { config, lib, pkgs, ... }: let
    fetchedPlugins = {
      "LDAP Authentication_24.0.0.0" = pkgs.fetchurl {
        url = "https://github.com/jellyfin/jellyfin-plugin-ldapauth/releases/download/v24/ldap-authentication_24.0.0.0.zip";
        hash = "sha256-O+H51qbOnqN15VbdMBNtF4qNvjXL6GbTDTRR3D/36AQ=";
      };

      "SSO Authentication_5.1.1" = pkgs.fetchurl {
        url = "https://github.com/K0lin/jellyfin-plugin-sso/releases/download/v5.1.1/sso-authentication_5.1.1.zip";
        hash = "sha256-2xJrR2O9o6N1T6IQMjL8A+8b+SnP7aNfLprznIdSM7E=";
      };

      "File Transformation_3.0.3.0" = pkgs.fetchurl {
        url = "https://github.com/IAmParadox27/jellyfin-plugin-file-transformation/releases/download/3.0.3.0/Release-12.2.0.zip";
        hash = "sha256-k7Jy7Sls6X3S4csQingVE3GNMGXsCP0iw+6hjghKEdc=";
      };

      "SeerrFin_1.9.6.0" = pkgs.fetchurl {
        url = "https://github.com/varunaditya-plus/SeerrFin/releases/download/1.9.6.0/Jellyfin.Plugin.SeerrFin_12.0.0.zip";
        hash = "sha256-VGmPxyIiA/JGysx3XU7e4ggYqQRrFiKn8Dr5ryjXqu8=";
      };

      "Subtitle Sorter_1.0.0.5" = pkgs.fetchurl {
        url = "https://github.com/bennystarfighter/jellyfin-subtitle-sorter/releases/download/v1.0.0.5/Jellyfin.Plugin.SubtitleSorter_1.0.0.5.zip";
        hash = "sha256-H07djGiodlAf0Hn1kGFIgjS3LNjtOureN3Lno5jL6U0=";
      };
    };

    unpackedPlugins = lib.mapAttrsToList (folder: zip:
      lib.nameValuePair folder (pkgs.runCommand "jellyfin-plugin-${folder}" {
        nativeBuildInputs = [ pkgs.unzip ];
      } ''
        mkdir -p $out
        unzip -q ${zip} -d $out
      '')
    ) fetchedPlugins;

    configFiles = {
      "system.xml" = ./jellyfin-config/system.xml;
      "network.xml" = ./jellyfin-config/network.xml;
      "metadata.xml" = ./jellyfin-config/metadata.xml;
      "database.xml" = ./jellyfin-config/database.xml;
      "encoding.xml" = ./jellyfin-config/encoding.xml;
      "branding.xml" = ./jellyfin-config/branding.xml;
    };

    libraries = {
      "+ Movies +" = {
        options = ./jellyfin-config/libraries/movies/options.xml;
        links = {
          "movies1.mblink" = "/media/videos_data/movies";
        };
        collections = [ "movies.collection" ];
      };

      "+ Movies GER +" = {
        options = ./jellyfin-config/libraries/movies-ger/options.xml;
        links = {
          "movies_ger.mblink" = "/media/videos_data/movies_ger";
          "movies_ger_shared.mblink" = "/media/videos_data/movies_ger_shared";
        };
        collections = [ "movies.collection" ];
      };

      "+ Shows +" = {
        options = ./jellyfin-config/libraries/shows/options.xml;
        links = {
          "shows.mblink" = "/media/videos/shows";
          "shows1.mblink" = "/media/videos_data/shows";
        };
        collections = [ "tvshows.collection" ];
      };

      "+ Shows GER +" = {
        options = ./jellyfin-config/libraries/shows-ger/options.xml;
        links = {
          "shows_ger.mblink" = "/media/videos_data/shows_ger";
          "shows_ger_shared.mblink" = "/media/videos_data/shows_ger_shared";
        };
        collections = [ "tvshows.collection" ];
      };

      "Shibari Study" = {
        options = ./jellyfin-config/libraries/shibari-study/options.xml;
        links = {
          "shibari_study.mblink" = "/media/videos_data/shibari_study";
        };
        collections = [ "tvshows.collection" ];
      };
    };

    emptyFile = pkgs.writeText "jellyfin-empty" "";

    libraryInstallCommands = lib.concatStringsSep "\n" (lib.concatLists (lib.mapAttrsToList
      (libName: libCfg:
        [ ''$install -d -o jellyfin -g jellyfin -m 0755 "$libs/${libName}"''
          ''$install -o jellyfin -g jellyfin -m 0644 ${libCfg.options} "$libs/${libName}/options.xml"''
        ]
        ++ lib.mapAttrsToList (linkName: target:
          let linkFile = pkgs.writeText "jellyfin-${libName}-${linkName}" target; in
          ''$install -o jellyfin -g jellyfin -m 0644 ${linkFile} "$libs/${libName}/${linkName}"''
        ) libCfg.links
        ++ map (collection:
          ''$install -o jellyfin -g jellyfin -m 0644 ${emptyFile} "$libs/${libName}/${collection}"''
        ) libCfg.collections
      ) libraries));

    pluginConfigFiles = {
      "Jellyfin.Plugin.FileTransformation.xml" = pkgs.writeText "Jellyfin.Plugin.FileTransformation.xml" ''
        <?xml version="1.0" encoding="utf-8"?>
        <PluginConfiguration xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xmlns:xsd="http://www.w3.org/2001/XMLSchema">
          <DebugLoggingState>Disabled</DebugLoggingState>
          <Transformations />
        </PluginConfiguration>
      '';

      "Jellyfin.Plugin.SubtitleSorter.xml" = pkgs.writeText "Jellyfin.Plugin.SubtitleSorter.xml" ''
        <?xml version="1.0" encoding="utf-8"?>
        <PluginConfiguration xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xmlns:xsd="http://www.w3.org/2001/XMLSchema">
          <Enabled>true</Enabled>
          <Filters>
            <Filter>
              <Enabled>true</Enabled>
              <Type>Episode</Type>
              <Identifier />
              <LocationFilter>{Directory}/Subs/{FileName}</LocationFilter>
            </Filter>
          </Filters>
        </PluginConfiguration>
      '';
    };

    ldapConfigTemplate = pkgs.writeText "jellyfin-ldap-auth.xml" ''
      <?xml version="1.0" encoding="utf-8"?>
      <PluginConfiguration xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xmlns:xsd="http://www.w3.org/2001/XMLSchema">
        <LdapUsers />
        <LdapServer>127.0.0.1</LdapServer>
        <LdapPort>3890</LdapPort>
        <UseSsl>false</UseSsl>
        <UseStartTls>false</UseStartTls>
        <SkipSslVerify>false</SkipSslVerify>
        <LdapBindUser>uid=jellyfin,ou=people,dc=stroby,dc=org</LdapBindUser>
        <LdapBindPassword>@JELLYFIN_LDAP_BIND_PASSWORD@</LdapBindPassword>
        <LdapBaseDn>ou=people,dc=stroby,dc=org</LdapBaseDn>
        <LdapSearchFilter>(memberOf=cn=jellyfin,ou=groups,dc=stroby,dc=org)</LdapSearchFilter>
        <LdapAdminBaseDn>ou=people,dc=stroby,dc=org</LdapAdminBaseDn>
        <LdapAdminFilter>(&amp;(objectClass=person)(memberOf=cn=admin,ou=groups,dc=stroby,dc=org))</LdapAdminFilter>
        <EnableLdapAdminFilterMemberUid>false</EnableLdapAdminFilterMemberUid>
        <LdapSearchAttributes>uid, mail, displayName</LdapSearchAttributes>
        <LdapClientCertPath />
        <LdapClientKeyPath />
        <LdapRootCaPath />
        <CreateUsersFromLdap>true</CreateUsersFromLdap>
        <AllowPassChange>false</AllowPassChange>
        <LdapUidAttribute>uid</LdapUidAttribute>
        <LdapUsernameAttribute>uid</LdapUsernameAttribute>
        <LdapPasswordAttribute>userPassword</LdapPasswordAttribute>
        <EnableLdapProfileImageSync>false</EnableLdapProfileImageSync>
        <RemoveImagesNotInLdap>false</RemoveImagesNotInLdap>
        <LdapProfileImageAttribute>jpegphoto</LdapProfileImageAttribute>
        <LdapProfileImageFormat>Default</LdapProfileImageFormat>
        <EnableAllFolders>false</EnableAllFolders>
        <EnabledFolders>
          <string>c6dfe7706884f874b6e08316fc0cc67d</string>
          <string>bbc91dfa77f3cb50b3ae0074b09d8d16</string>
          <string>332c65a0f0acaabf87e5eef86ecf318b</string>
          <string>03d3ba54f41dfdbbce97bd6048e38028</string>
        </EnabledFolders>
        <PasswordResetUrl>https://auth.${config.my.domains.public}/reset-password/step1</PasswordResetUrl>
      </PluginConfiguration>
    '';

    ssoConfigTemplate = pkgs.writeText "jellyfin-sso-auth.xml" ''
      <?xml version="1.0" encoding="utf-8"?>
      <PluginConfiguration xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xmlns:xsd="http://www.w3.org/2001/XMLSchema">
        <SamlConfigs />
        <OidConfigs>
          <item>
            <key>
              <string>authelia</string>
            </key>
            <value>
              <PluginConfiguration>
                <OidEndpoint>https://auth.${config.my.domains.public}</OidEndpoint>
                <OidClientId>jellyfin</OidClientId>
                <OidSecret>@JELLYFIN_OIDC_CLIENT_SECRET@</OidSecret>
                <Enabled>true</Enabled>
                <EnableAuthorization>true</EnableAuthorization>
                <EnableAllFolders>false</EnableAllFolders>
                <ApplyContentDownloadPermissionOnEveryLogin>false</ApplyContentDownloadPermissionOnEveryLogin>
                <EnabledFolders>
                  <string>c6dfe7706884f874b6e08316fc0cc67d</string>
                  <string>bbc91dfa77f3cb50b3ae0074b09d8d16</string>
                  <string>332c65a0f0acaabf87e5eef86ecf318b</string>
                  <string>03d3ba54f41dfdbbce97bd6048e38028</string>
                </EnabledFolders>
                <AdminRoles>
                  <string>admin</string>
                </AdminRoles>
                <PreserveAdminPermissions>true</PreserveAdminPermissions>
                <Roles>
                  <string>jellyfin</string>
                </Roles>
                <EnableFolderRoles>false</EnableFolderRoles>
                <EnableLiveTvRoles>false</EnableLiveTvRoles>
                <EnableLiveTv>false</EnableLiveTv>
                <EnableLiveTvManagement>false</EnableLiveTvManagement>
                <LiveTvRoles />
                <LiveTvManagementRoles />
                <FolderRoleMappings />
                <RoleClaim>groups</RoleClaim>
                <OidScopes>
                  <string>groups</string>
                </OidScopes>
                <OverrideDefaultScopes>false</OverrideDefaultScopes>
                <OidAuthorizationParameters />
                <DefaultProvider>Jellyfin.Plugin.LDAP_Auth.LdapAuthenticationProviderPlugin</DefaultProvider>
                <SchemeOverride>https</SchemeOverride>
                <NewPath>true</NewPath>
                <CanonicalLinks />
                <DefaultUsernameClaim>preferred_username</DefaultUsernameClaim>
                <DisableHttps>false</DisableHttps>
                <DisablePushedAuthorization>true</DisablePushedAuthorization>
                <DoNotValidateEndpoints>false</DoNotValidateEndpoints>
                <DoNotValidateIssuerName>false</DoNotValidateIssuerName>
                <DoNotLoadProfile>false</DoNotLoadProfile>
              </PluginConfiguration>
            </value>
          </item>
        </OidConfigs>
      </PluginConfiguration>
    '';

    configInstallCommands = lib.concatStringsSep "\n" (lib.mapAttrsToList
      (name: src: ''$install -o jellyfin -g jellyfin -m 0600 ${src} "$cfg/${name}"'')
      configFiles);

    pluginConfigInstallCommands = lib.concatStringsSep "\n" (lib.mapAttrsToList
      (name: src: ''$install -o jellyfin -g jellyfin -m 0600 ${src} "$plugins/configurations/${name}"'')
      (pluginConfigFiles // {
        "Jellyfin.Plugin.SeerrFin.xml" = config.sops.templates."jellyfin-seerrfin.xml".path;
      }));

    pluginInstallCommands = lib.concatStringsSep "\n" (map
      (p: let
        folder = p.name;
        src = p.value;
      in ''
        $rm -rf "$plugins/${folder}"
        $cp -r --no-preserve=mode,ownership ${src} "$plugins/${folder}"
        $chown -R jellyfin:jellyfin "$plugins/${folder}"
      '')
      unpackedPlugins);

    configScript = pkgs.writeScriptBin "jellyfin-config" #fish
      ''
      #!${pkgs.fish}/bin/fish
      set cfg /var/lib/jellyfin/config
      set plugins /var/lib/jellyfin/plugins
      set libs /var/lib/jellyfin/root/default
      set install ${pkgs.coreutils}/bin/install
      set rm ${pkgs.coreutils}/bin/rm
      set cp ${pkgs.coreutils}/bin/cp
      set chown ${pkgs.coreutils}/bin/chown
      set cat ${pkgs.coreutils}/bin/cat
      set mktemp ${pkgs.coreutils}/bin/mktemp

      function install_xml_with_secret
          set -l template $argv[1]
          set -l marker $argv[2]
          set -l secret_file $argv[3]
          set -l dest $argv[4]

          set -l secret ($cat $secret_file | string collect)

          set -l content ($cat $template | string collect -N)
          set content (string replace -a -- $marker $secret $content | string collect -N)

          set -l tmp ($mktemp)
          printf "%s" $content > $tmp
          $install -o jellyfin -g jellyfin -m 0600 $tmp $dest
          $rm -f $tmp
      end

      $install -d -o jellyfin -g jellyfin -m 0700 $cfg $plugins/configurations $libs

      ${configInstallCommands}

      ${libraryInstallCommands}

      $rm -rf "$libs/Audiobooks" "$libs/Books" "$plugins/Bookshelf_13.0.0.0" "$plugins/configurations/Jellyfin.Plugin.Bookshelf.xml"

      ${pluginInstallCommands}

      ${pluginConfigInstallCommands}

      install_xml_with_secret ${ldapConfigTemplate} "@JELLYFIN_LDAP_BIND_PASSWORD@" ${config.my.secrets.jellyfin_lldap_bind_password.path} "$plugins/configurations/LDAP-Auth.xml"
      install_xml_with_secret ${ssoConfigTemplate} "@JELLYFIN_OIDC_CLIENT_SECRET@" ${config.my.secrets.jellyfin_oidc_client_secret.path} "$plugins/configurations/SSO-Auth.xml"
      '';

    fixSsoProviderScript = pkgs.writeScriptBin "jellyfin-fix-auth-provider" #fish
      ''
      #!${pkgs.fish}/bin/fish
      set db /var/lib/jellyfin/data/jellyfin.db
      set sqlite ${pkgs.sqlite}/bin/sqlite3
      set ldap_provider Jellyfin.Plugin.LDAP_Auth.LdapAuthenticationProviderPlugin
      set sso_provider Jellyfin.Plugin.SSO_Auth.Api.SSOController

      test -f $db; or exit 0

      $sqlite -cmd '.timeout 5000' $db "
        UPDATE Users
           SET AuthenticationProviderId = '$ldap_provider'
         WHERE AuthenticationProviderId = '$sso_provider';
        UPDATE Users
           SET PasswordResetProviderId = '$ldap_provider'
         WHERE PasswordResetProviderId IS NULL
            OR PasswordResetProviderId != '$ldap_provider';
      "
      echo "Ensured Jellyfin users use the LDAP auth provider and LDAP password reset provider"
      '';
  in {
    my.data_groups.media.writers = [ "jellyfin" ];

    services.jellyfin.enable = true;

    my.authelia.oidcClientHashes.jellyfin =
      config.my.secrets.jellyfin_oidc_client_secret.path;

    services.authelia.instances.main.settings.identity_providers.oidc = {
      authorization_policies.jellyfin = {
        default_policy = "deny";
        rules = [
          {
            policy = "one_factor";
            subject = "group:jellyfin";
          }
        ];
      };

      clients = [
        {
          client_id = "jellyfin";
          client_name = "Jellyfin";
          client_secret = "{{ env \"OIDC_JELLYFIN_CLIENT_SECRET_HASH\" }}";
          public = false;
          consent_mode = "implicit";
          require_pkce = false;
          redirect_uris = [
            "https://media.${config.my.domains.public}/sso/OID/redirect/authelia"
          ];
          scopes = [ "openid" "profile" "email" "groups" ];
          response_types = [ "code" ];
          grant_types = [ "authorization_code" ];
          authorization_policy = "jellyfin";
          id_token_signed_response_alg = "RS256";
          token_endpoint_auth_method = "client_secret_post";
        }
      ];
    };

    sops.templates."jellyfin-seerrfin.xml" = {
      content = lib.replaceStrings
        [ "@JELLYFIN_SEERRFIN_API_KEY@" ]
        [ config.sops.placeholder.jellyfin_seerrfin_api_key ]
        (builtins.readFile ./jellyfin-config/seerrfin.xml.in);
      owner = "root";
      mode = "0400";
    };

    systemd.services.jellyfin-config = {
      description = "Install declarative Jellyfin configuration";
      wantedBy = [ "multi-user.target" ];
      before = [ "jellyfin.service" ];
      after = [ "sops-install-secrets.service" ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
      };
      script = lib.getExe configScript;
    };

    systemd.services.jellyfin-fix-auth-provider = {
      description = "Fix Jellyfin users created via SSO so LDAP login also works";
      wantedBy = [ "multi-user.target" ];
      before = [ "jellyfin.service" ];
      serviceConfig = {
        Type = "oneshot";
        User = "jellyfin";
        Group = "jellyfin";
      };
      script = lib.getExe fixSsoProviderScript;
    };

    systemd.timers.jellyfin-fix-auth-provider = {
      description = "Periodically fix SSO-created Jellyfin auth providers";
      wantedBy = [ "timers.target" ];
      timerConfig = {
        Unit = "jellyfin-fix-auth-provider.service";
        OnBootSec = "1min";
        OnUnitActiveSec = "1min";
      };
    };

    systemd.services.jellyfin = {
      requires = [ "jellyfin-config.service" ];
      after = [ "jellyfin-config.service" "lldap.service" ];
      wants = [ "lldap.service" ];
      restartTriggers = [
        configScript
        ldapConfigTemplate
        ssoConfigTemplate
        config.sops.templates."jellyfin-seerrfin.xml".path
      ] ++ lib.attrValues configFiles ++ lib.attrValues pluginConfigFiles;
    };

    # Client Discovery (7359/UDP): Allows clients to discover Jellyfin on the local network. A broadcast message to this port will return detailed information about your server that includes name, ip-address and ID.
    networking.firewall.allowedUDPPorts = [ 7359 ];

    my.web_services."media" = {
      domains = "all";
      root = {
        proxyPass = "http://127.0.0.1:8096/";
        proxyWebsockets = true;
        extraConfig = ''
          # Large movie downloads can stall for long periods on an unstable
          # uplink. NixOS's recommended proxy settings default these to 60s,
          # which aborts resumable downloads mid-transfer. Raise them to 1h.
          proxy_connect_timeout 30s;
          proxy_read_timeout 3600s;
          proxy_send_timeout 3600s;
          send_timeout 3600s;

          # Do not buffer/download responses to /var/cache/nginx (which lives
          # on the 4G tmpfs root here). Streaming directly lets clients seek
          # and resume via HTTP Range without filling tmpfs.
          proxy_buffering off;
        '';
      };
    };

    # Backups
    my.backups.shibari_study = {
      paths = [ "/media/videos_data/shibari_study" ];
      group = "media";
      repos.fritz_behns = {
        externalPath = "/volume1/BackUp/asus_server/study";
        startAt = "*-*-* 01:30";
      };
    };

    preservation.preserveAt."/persistent".directories = [
      {
        directory = "/var/lib/jellyfin";
        user = "jellyfin";
        group = "jellyfin";
        mode = "0700";
      }
      {
        directory = "/var/cache/jellyfin";
        user = "jellyfin";
        group = "jellyfin";
        mode = "0700";
      }
    ];
  };
}
