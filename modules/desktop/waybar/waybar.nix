{
flake.modules.homeManager.waybar-desktop = { pkgs, ... }: {
  programs.waybar = {
    enable = true;
  };
  programs.waybar.package = pkgs.waybar.overrideAttrs (oa: {
    mesonFlags = (oa.mesonFlags or [ ]) ++ [ "-Dexperimental=true" ];
  });
};

flake.modules.nixos.waybar-desktop = { config, lib, ... }: {
  systemd.tmpfiles.settings."50-user-waybar" = lib.mkIf config.preservation.enable {
    "/home/${config.my.username}/.config/waybar".d = {
      user = config.my.username;
      group = "users";
      mode = "0755";
    };
  };
};
}
