{ inputs, ... }: {
  flake-file.inputs.bachelor-thesis = {
    url = "github:MaartenBehn/bachelor_thesis";
    inputs.nixpkgs.follows = "nixpkgs";
  };

  flake.modules.nixos.server = { lib, pkgs, ... }: {
    imports = [ inputs.bachelor-thesis.nixosModules.default ];

    services.bachelor-thesis = {
      enable = true;
      host = "127.0.0.1";
      port = 8091;
    };

    systemd.services.bachelor-thesis.wantedBy = lib.mkForce [ ];

    my.web_services."bachelor" = {
      domains = "public";
      root = {
        proxyPass = "http://127.0.0.1:8091";
      };

      on_demand = {
        startUnits = [ "bachelor-thesis.service" ];
        stopUnits = [ "bachelor-thesis.service" ];
        idleTimeout = 900;
        wakeTimeout = 300;
        check = pkgs.writeScriptBin "on-demand-check-bachelor" #fish
          ''
          #!${pkgs.fish}/bin/fish
          ${pkgs.curl}/bin/curl --head --fail --silent --show-error --max-time 5 \
              --output /dev/null \
              http://127.0.0.1:8091/
          '';
      };
    };
  };
}
