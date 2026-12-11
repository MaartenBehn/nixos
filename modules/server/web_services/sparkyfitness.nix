{ inputs, ... }: {
  flake-file.inputs.sparkyfitness = { 
    url = "github:CodeWithCJ/SparkyFitness";
    inputs.nixpkgs.follows = "nixpkgs";
  };

  my.secrets.server = {
    "sparkyfitness_db_password" = { 
      bitwarden = { name = "sparkyfitness"; field = "db_password"; };
      owner = "sparkyfitness";  
    };
    "sparkyfitness_app_db_password" = { 
      bitwarden = { name = "sparkyfitness"; field = "app_db_password"; };
      owner = "sparkyfitness";  
    };
    "sparkyfitness_encryption_key" = { 
      bitwarden = { name = "sparkyfitness"; field = "encryption_key"; };
      owner = "sparkyfitness";  
    };
    "sparkyfitness_auth_secret" = { 
      bitwarden = { name = "sparkyfitness"; field = "auth_secret"; };
      owner = "sparkyfitness";  
    };
  };

  flake.modules.nixos.server = { config, lib, pkgs, ... }: let
    sparkyPkgs = inputs.sparkyfitness.packages.${pkgs.stdenv.hostPlatform.system};
    # The upstream packages run typecheck/lint/tests in checkPhase, which OOMs
    # in the Nix build sandbox. The build output is unaffected, so skip checks.
    backendPackage = sparkyPkgs.sparkyfitness-server.overrideAttrs (_: { doCheck = false; });
    frontendPackage = sparkyPkgs.sparkyfitness-frontend.overrideAttrs (_: { doCheck = false; });
  in {
    imports = [
      inputs.sparkyfitness.nixosModules.sparkyfitness
    ];

    sops.templates."sparkyfitness.env" = {
      content = ''
        SPARKY_FITNESS_DB_PASSWORD=${config.sops.placeholder."sparkyfitness_db_password"}
        SPARKY_FITNESS_APP_DB_PASSWORD=${config.sops.placeholder."sparkyfitness_app_db_password"}
        SPARKY_FITNESS_API_ENCRYPTION_KEY=${config.sops.placeholder."sparkyfitness_encryption_key"}
        BETTER_AUTH_SECRET=${config.sops.placeholder."sparkyfitness_auth_secret"}
      '';
      owner = "sparkyfitness";
    }; 

    services.sparkyfitness = {
      enable = true;
      frontendUrl = "https://fitness.${config.my.domains.public}";
      environmentFile = config.sops.templates."sparkyfitness.env".path;
      backendPackage = lib.mkForce backendPackage;
      frontendPackage = lib.mkForce frontendPackage;
      port = 8002;
      database.package = pkgs.postgresql_17;
      nginx = {
        enable = true;
        virtualHost = "fitness.${config.my.domains.public}";
      };
    };

    services.nginx.virtualHosts."fitness.${config.my.domains.public}" = {
      useACMEHost = config.my.domains.public;
      forceSSL = true;
      listenAddresses = [ "0.0.0.0" "10.1.0.2" "10.2.0.1" "[::]" "[fd00:11::2]" "[fd00:12::1]" ];

      locations = {
        "/".extraConfig = ''
          add_header X-Content-Type-Options "nosniff";
          proxy_set_header X-Forwarded-Ssl on;
          proxy_set_header Connection "Close";

          client_body_buffer_size 128k;

          proxy_connect_timeout 90;
          proxy_send_timeout 90;
          proxy_read_timeout 90;
          proxy_buffers 4 32k;
          client_max_body_size 0;
          proxy_pass_header Authorization;

          proxy_redirect off;
        '';

        "/assets/".extraConfig = ''
          add_header X-Content-Type-Options "nosniff";
          proxy_set_header X-Forwarded-Ssl on;
          proxy_set_header Connection "Close";

          client_body_buffer_size 128k;

          proxy_connect_timeout 90;
          proxy_send_timeout 90;
          proxy_read_timeout 90;
          proxy_buffers 4 32k;
          client_max_body_size 0;
          proxy_pass_header Authorization;

          proxy_redirect off;
        '';

        "^~ /api/".extraConfig = ''
          add_header X-Content-Type-Options "nosniff";
          proxy_set_header X-Forwarded-Ssl on;
          proxy_set_header Connection "Close";

          client_body_buffer_size 128k;

          proxy_connect_timeout 90;
          proxy_send_timeout 90;
          proxy_read_timeout 90;
          proxy_buffers 4 32k;
          client_max_body_size 0;
          proxy_pass_header Authorization;

          proxy_redirect off;
        '';

        "/health-data".extraConfig = ''
          add_header X-Content-Type-Options "nosniff";
          proxy_set_header X-Forwarded-Ssl on;
          proxy_set_header Connection "Close";

          client_body_buffer_size 128k;

          proxy_connect_timeout 90;
          proxy_send_timeout 90;
          proxy_read_timeout 90;
          proxy_buffers 4 32k;
          client_max_body_size 0;
          proxy_pass_header Authorization;

          proxy_redirect off;
        '';

        "^~ /uploads/".extraConfig = ''
          add_header X-Content-Type-Options "nosniff";
          proxy_set_header X-Forwarded-Ssl on;
          proxy_set_header Connection "Close";

          client_body_buffer_size 128k;

          proxy_connect_timeout 90;
          proxy_send_timeout 90;
          proxy_read_timeout 90;
          proxy_buffers 4 32k;
          client_max_body_size 0;
          proxy_pass_header Authorization;

          proxy_redirect off;
        '';

        "^~ /mcp".extraConfig = ''
          add_header X-Content-Type-Options "nosniff";
          proxy_set_header X-Forwarded-Ssl on;
          proxy_set_header Connection "Close";

          client_body_buffer_size 128k;

          proxy_connect_timeout 90;
          proxy_send_timeout 90;
          proxy_read_timeout 90;
          proxy_buffers 4 32k;
          client_max_body_size 0;
          proxy_pass_header Authorization;

          proxy_redirect off;
        '';
      };
    };


    my.backups.sparkyfitness = {
      paths = [ "/var/lib/sparkyfitness" ];
      group = "sparkyfitness";
      repos = {
        fritz_behns = {
          externalPath = "/volume1/BackUp/asus_server/sparkyfitness";
          startAt = "*-*-* 06:00";
        };
        proxy = {
          externalPath = "/backup/sparkyfitness";
          startAt = "*-*-* 06:00";
        };
      };
    };
    preservation.preserveAt."/persistent".directories = [
      {
        directory = "/var/lib/sparkyfitness";
        user = "sparkyfitness";
        group = "sparkyfitness";
        mode = "0700";
      }
    ];
  };
}
