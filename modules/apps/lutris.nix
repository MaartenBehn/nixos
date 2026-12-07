{
  flake.modules.nixos.games = { pkgs, config, ... }: {
    environment.systemPackages = with pkgs; [
      (lutris.override {
        extraLibraries =  pkgs: [
          # List library dependencies here
        ];
        extraPkgs = pkgs: [
          # List package dependencies here
        ];
      })
    ];

    preservation.preserveAt."/persistent".users.${config.my.username}.directories = [
      ".config/lutris"
      ".local/share/lutris"
    ];
  };
}
