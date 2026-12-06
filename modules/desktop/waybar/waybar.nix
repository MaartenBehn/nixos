{
flake.modules.homeManager.hyprland = { pkgs, ... }: {
  programs.waybar = {
    enable = true;
  };
  programs.waybar.package = pkgs.waybar.overrideAttrs (oa: {
    mesonFlags = (oa.mesonFlags or [ ]) ++ [ "-Dexperimental=true" ];
  });
};

flake.modules.nixos.hyprland = { config, lib, ... }: {
  systemd.tmpfiles.settings."50-user-waybar" = lib.mkIf config.preservation.enable {
    "/home/${config.username}/.config/waybar".d = {
      user = config.username;
      group = "users";
      mode = "0755";
    };
  };
};
}
