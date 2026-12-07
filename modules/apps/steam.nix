{
  flake.modules.nixos.games = { pkgs, config, ... }: {
    programs.steam = {
      enable = true;
      remotePlay.openFirewall = true; # Open ports in the firewall for Steam Remote Play
      dedicatedServer.openFirewall = true; # Open ports in the firewall for Source Dedicated Server
    };

    environment.systemPackages = with pkgs; [
      protonup-ng
    ];

    environment.sessionVariables.STEAM_EXTRA_COMPAT_TOOLS_PATHS = "\${HOME}/.steam/root/compatibilitytools.d";

    preservation.preserveAt."/persistent".users.${config.my.username}.directories = [
      ".local/share/Steam"
      ".steam"
    ];
  };
}
