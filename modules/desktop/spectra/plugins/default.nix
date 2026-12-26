{
  flake.modules.homeManager.spectra = { pkgs, inputs, ... }: {
    home.packages = [ pkgs.jq pkgs.procps pkgs.gawk ];

    programs.spectra.plugins.system-resources.src = ./system-resources;
    programs.spectra.plugins.inactive-workspaces.src = ./inactive-workspaces;

    programs.spectra.plugins.workspace-windows = {
      src = ./workspace-windows;
      settings.rules = [
        { match = "^spectra-music$"; icon = "music_note"; short = "music"; }
      ];
    };
  };
}
