{
  flake.modules.homeManager.hyprland = { pkgs, config, ... }: {
    home.packages = (with pkgs; [
      hyprland
      wayland
      seahorse
      btop
    ]);
  };

  flake.modules.homeManager.waybar-desktop = { pkgs, config, ... }: {
    home.packages = (with pkgs; [
      swappy                            # snapshot editing tool
      python3
      killall
      awww
      #inputs.hypr-contrib.packages.${config.system_type}.grimblast
      grimblast
      hyprpicker
      #inputs.hyprmag.packages.${config.system_type}.hyprmag
      #hyprmag
      grim
      slurp
      wl-clip-persist
      cliphist
      wf-recorder
      glib

      networkmanagerapplet
      blueman
      poweralertd                       # Battery notifications
      brightnessctl                     # Brightness
    ]);
  };

}
