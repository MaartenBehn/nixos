{
  flake.modules.homeManager.spectra = { pkgs, inputs, ... }: {
    home.packages = [ pkgs.jq ];

    programs.spectra.plugins.free-space.src = ./free-space;

    programs.spectra.plugins.workspace-windows = {
      src = ./workspace-windows;
      settings.rules = [
        { match = "^spectra-music$"; icon = "music_note"; short = "music"; }
      ];
    };

    programs.spectra.plugins.inactive-workspaces.src = ./inactive-workspaces;
  };
}
