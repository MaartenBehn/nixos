{
  my.secrets.server = {
    "lldap_admin_password" = {
      bitwarden = { name = "LLDAP"; field = "password"; };
      owner = "root";
      mode = "0440";
    };

    "lldap_jwt_secret" = {
      bitwarden = { name = "LLDAP"; field = "jwt_secret"; };
      owner = "root";
      mode = "0440";
    };

    "lldap_key_seed" = {
      bitwarden = { name = "LLDAP"; field = "key_seed"; };
      owner = "root";
    };
  };

  flake.modules.nixos.server = { config, lib, pkgs, ... }: {
    users.groups.lldap = { };
    users.users.lldap = {
      isSystemUser = true;
      group = "lldap";
      home = "/var/lib/lldap";
    };

    sops.secrets.lldap_admin_password.group = "lldap";
    sops.secrets.lldap_jwt_secret.group = "lldap";

    sops.templates."lldap.env" = {
      content = ''
        LLDAP_KEY_SEED=${config.sops.placeholder.lldap_key_seed}
      '';
      owner = "root";
      mode = "0400";
    };

    preservation.preserveAt."/persistent".directories = [
      {
        directory = "/var/lib/lldap";
        user = "lldap";
        group = "lldap";
        mode = "0750";
      }
    ];

    my.backups.lldap = {
      paths = [ "/var/lib/lldap" ];
      group = "lldap";
      repos = {
        fritz_behns = {
          externalPath = "/volume1/BackUp/asus_server/lldap";
          startAt = "*-*-* 04:30";
        };
        proxy = {
          externalPath = "/backup/lldap";
          startAt = "*-*-* 04:50";
        };
      };
    };

    services.lldap = {
      enable = true;
      database.type = "sqlite";
      environmentFile = config.sops.templates."lldap.env".path;

      environment = {
        LLDAP_JWT_SECRET_FILE = config.my.secrets.lldap_jwt_secret.path;
      };

      settings = {
        ldap_host = "127.0.0.1";
        ldap_port = 3890;
        http_host = "127.0.0.1";
        http_port = 17170;
        http_url = "https://lldap.${config.my.domains.public}";
        ldap_base_dn = "dc=stroby,dc=org";
        ldap_user_dn = "stroby";
        ldap_user_email = "maarten.behn@gmail.com";
        ldap_user_pass_file = config.my.secrets.lldap_admin_password.path;
        force_ldap_user_pass_reset = false;
        key_file = "";
      };
    };

    services.lldap.silenceForceUserPassResetWarning = true;

    systemd.services.lldap.serviceConfig.DynamicUser = lib.mkForce false;

    my.web_services."lldap" = {
      domains = "public";
      root = {
        proxyPass = "http://127.0.0.1:17170";
        proxyWebsockets = true;
      };
    };

    networking.extraHosts = "127.0.0.1 lldap.${config.my.domains.public}";
  };
}
