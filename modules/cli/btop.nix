{
 flake.modules.homeManager.cli.programs.btop = {
    enable = true;

    settings = {
      color_theme = "TTY";
      theme_background = false;
      update_ms = 500;
      rounded_corners = false;
    };
  };

  flake.modules.nixos.cli = { config, lib, ... }: {
    systemd.tmpfiles.settings."50-user-btop" = lib.mkIf config.preservation.enable {
      "/home/${config.my.username}/.config/btop".d = {
        user = config.my.username;
        group = "users";
        mode = "0755";
      };
    };
  };
}
