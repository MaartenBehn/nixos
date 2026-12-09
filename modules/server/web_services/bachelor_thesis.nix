{ inputs, ... }: {
  flake-file.inputs.bachelor-thesis = {
    url = "github:MaartenBehn/bachelor_thesis";
    inputs.nixpkgs.follows = "nixpkgs";
  };

  flake.modules.nixos.server = {
    imports = [ inputs.bachelor-thesis.nixosModules.default ];

    services.bachelor-thesis = {
      enable = true;
      host = "127.0.0.1";
      port = 8091;
    };

    my.web_services."bachelor" = {
      domains = "public";
      root = {
        proxyPass = "http://127.0.0.1:8091";
      };
    };
  };
}
