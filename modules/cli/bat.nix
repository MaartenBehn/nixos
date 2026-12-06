{
  flake.modules.homeManager.cli = { pkgs, ... }: {
    programs.bat = {
      enable = true;
      config = {
        pager = "less -FR";
        theme = "gruvbox-dark";
      };
      extraPackages = with pkgs.bat-extras; [
        batman
        batpipe
        batgrep
      ];
    };
  };

  flake.modules.nixos.cli = { config, lib, ... }: {
    systemd.tmpfiles.settings."50-user-bat" = lib.mkIf config.preservation.enable {
      "/home/${config.username}/.config/bat".d = {
        user = config.username;
        group = "users";
        mode = "0755";
      };
    };
  };
}
