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
      "/home/${config.my.username}/.config/bat".d = {
        user = config.my.username;
        group = "users";
        mode = "0755";
      };
    };
  };
}
