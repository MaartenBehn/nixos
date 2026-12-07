{ self, ... }: {
  flake.modules.homeManager.yt-dlp = { pkgs, pkgs-unstable, ... }: {
    home.packages = with pkgs; [
      deno
    ];

    programs.yt-dlp = {
      enable = true;
      package = pkgs-unstable.yt-dlp;
      settings = {
        js-runtimes = "deno";
      };
    };
  };

  flake.modules.homeManager.cli-full = {
    imports = [
      self.modules.homeManager.yt-dlp
    ];
  };

  flake.modules.nixos.cli-full = { config, lib, ... }: {
    systemd.tmpfiles.settings."50-user-yt-dlp" = lib.mkIf config.preservation.enable {
      "/home/${config.my.username}/.config/yt-dlp".d = {
        user = config.my.username;
        group = "users";
        mode = "0755";
      };
    };
  };
}
