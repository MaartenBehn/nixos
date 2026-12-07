{
  flake.modules.nixos.hyprland = { pkgs, config, ... }: {
    # Audio
    #services.pulseaudio.enable = false;

    security.rtkit.enable = true;
    # rtkit is optional but recommended
    services.pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
      # If you want to use JACK applications, uncomment this
      #jack.enable = true;

      # use the example session manager (no others are packaged yet so this is enabled by default,
      # no need to redefine it in your config for now)
      #media-session.enable = true;
    };
    #hardware.alsa.enablePersistence = true;
    environment.systemPackages = with pkgs; [ pulseaudioFull ];

    preservation.preserveAt."/persistent".users.${config.my.username}.directories = [
      ".local/state/wireplumber"
    ];
  };
}
