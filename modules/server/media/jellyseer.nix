{
  flake.modules.nixos.server = { lib, pkgs, ... }: {
    services.jellyseerr = {
      enable = true;
      port = 5055;
    };

    systemd.targets.seerr.wantedBy = lib.mkForce [ ];
    
    my.web_services."seerr" = {
      domains = "public";
      root = {
        proxyPass = "http://127.0.0.1:5055/"; 
      };

      on_demand = {
        startUnits = [ "seerr.service" ];
        stopUnits = [ "seerr.service" ];
        idleTimeout = 900;
        wakeTimeout = 300;
        check = pkgs.writeScriptBin "on-demand-check-seerr" #fish
          ''
          #!${pkgs.fish}/bin/fish
          ${pkgs.curl}/bin/curl --fail --silent --show-error --max-time 5 \
              --output /dev/null \
              http://127.0.0.1:5055/api/v1/status
          '';
      };
    };
    # seerr runs with DynamicUser, so its StateDirectory lives under
    # /var/lib/private with a systemd-managed owner.
    preservation.preserveAt."/persistent".directories = [
      "/var/lib/private/jellyseerr"
    ];
  };
}
