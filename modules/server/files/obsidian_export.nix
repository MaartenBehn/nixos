{ inputs, ... }:
{
  flake-file.inputs.obsidian_export = {
    url = "github:MaartenBehn/obsidian_export";
    inputs.nixpkgs.follows = "nixpkgs";
  };

  flake.modules.nixos.server = {
    imports = [ inputs.obsidian_export.nixosModules.default ];

    services.obsidian-export = {
      enable = true;
      extraGroups = [ "notes" ];
      notesDir = "/notes";
      dataDir = "/var/lib/obsidian_export";
    };

    my.web_services."notes" = {
      domains = "all";
      root = {
        root = "/var/lib/obsidian_export/public";
        extraConfig = ''
          try_files $uri $uri.html /index.html =404;
        '';
      };
    };
    preservation.preserveAt."/persistent".directories = [
      "/var/lib/obsidian_export"
      "/home/obsidian_export"
    ];
  };
}
