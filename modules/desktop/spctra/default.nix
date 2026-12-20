{
  flake-file.inputs = {
    spectra = {
      url = "github:spectra-org/shell";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  flake.modules.nixos.spectra = { pkgs, inputs, ... }: {
    imports = [ inputs.spectra.nixosModules.default ];
  };

  flake.modules.homeManager.spectra = { pkgs, inputs, ... }: {
    imports = [ 
      inputs.spectra.homeManagerModules.default 
    ];

    programs.spectra.shell = {
      enable = true;
      settings = {
        lock.animation_look = "push";
        bar.workspaces.look = "numbers";

        wallpaper = {
          dir = "~/nixos/assets/wallpapers";
          enable = true;
          fit = "cover";
          modes = { };
          picker_choices = false;
          private = [ ];
          rotation.enable = false;
          rotation.folder = "";
          rotation.minutes = 30;
          share_linger_s = 0;
          thumbnails = true;
        };
      };
    };

    programs.spectra.music.enable = true;
    programs.spectra.calendar.enable = true;
    programs.spectra.vault.enable = true;
  };
}
