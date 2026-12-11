{ inputs, ... }: {
  flake-file.inputs.nixpkgs-wanderer.url = "github:charludo/nixpkgs/wanderer-split-secrets";

  my.secrets.server = {
    "meili_master_key" = { 
      bitwarden = { name = "Melisearch"; field = "Master Key"; };
      mode = "0400"; 
      owner = "root";
    };
    "wanderer_pb_encryption_key" = { 
      bitwarden = { name = "Wanderer"; field = "pb_encryption_key"; };
      mode = "0400"; 
      owner = "root";
    };
    "wanderer_proxy_secret" = { 
      bitwarden = { name = "Wanderer"; field = "proxy_secret"; };
      mode = "0400"; 
      owner = "root";
    };
  };

  flake.modules.nixos.server = {config, ... }: {

    imports = [
      "${inputs.nixpkgs-wanderer}/nixos/modules/services/web-apps/wanderer.nix"

      {
        nixpkgs.overlays = [
          (final: prev: {
            wanderer = inputs.nixpkgs-wanderer.legacyPackages.${prev.stdenv.hostPlatform.system}.wanderer;
            wanderer-web = inputs.nixpkgs-wanderer.legacyPackages.${prev.stdenv.hostPlatform.system}.wanderer-web;
          })
        ];
      }
    ];
    
    services.meilisearch.masterKeyFile = config.my.secrets."meili_master_key".path;

    services.wanderer = {
      enable = true;
      host = "127.0.0.1";
      port = 8003;
      openFirewall = false;
      
      pocketbase = {
        host = "127.0.0.1";
        port = 8004;
      };

      meilisearch.enable = true;

      settings = {
        ORIGIN = "https://wanderer.stroby.org";
        PUBLIC_DISABLE_SIGNUP = false;
        PUBLIC_PRIVATE_INSTANCE = false;
        PUBLIC_POCKETBASE_URL = "https://wanderer-db.local.stroby.org";
      };
      secrets = {
        shared.POCKETBASE_PROXY_SECRET = config.my.secrets."wanderer_proxy_secret".path;
        backend.POCKETBASE_ENCRYPTION_KEY = config.my.secrets."wanderer_pb_encryption_key".path;
        backend.MEILI_MASTER_KEY = config.my.secrets."meili_master_key".path;
      };
    };

    my.web_services."wanderer" = {
      domains = "all";
      root = {
        proxyPass = "http://127.0.0.1:${toString config.services.wanderer.port}";
        proxyWebsockets = true;    
      };
    };

    my.web_services."wanderer-db" = {
      domains = "local";
      root = {
        proxyPass = "http://127.0.0.1:${toString config.services.wanderer.pocketbase.port}";
        proxyWebsockets = true;    
      };
    };
    # wanderer and meilisearch run as DynamicUser, so their StateDirectory
    # lives under /var/lib/private with a systemd-managed owner.
    preservation.preserveAt."/persistent".directories = [
      "/var/lib/private/wanderer"
      "/var/lib/private/meilisearch"
    ];
  };
}
