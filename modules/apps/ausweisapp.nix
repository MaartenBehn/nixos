{
  flake.modules.homeManager.apps = { pkgs, ... }: {
    home.packages = (with pkgs; [
      ausweisapp
    ]);
  };

  flake.modules.nixos.apps = { pkgs, config, ... }: {
    networking.firewall = {
      allowedTCPPorts = [
        24727
      ];
      allowedUDPPorts = [
        24727
      ];
    };

    preservation.preserveAt."/persistent".users.${config.my.username}.directories = [
      ".config/AusweisApp"
      ".local/share/AusweisApp2"
    ];
  };

}
