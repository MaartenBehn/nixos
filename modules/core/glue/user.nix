{ config, self, ... }: let
  global_config = config;
in {
  flake.modules.nixos.core = { config, lib, ... }: {

    users.users."${config.my.username}" = lib.mkIf (config.my.username != "root") {
      isNormalUser = true;

      extraGroups = [
        "wheel"

        # Move
        "media"
        "nginx"
      ];
    };

    home-manager.users.${config.my.username}.imports = builtins.map 
      (name: self.modules.homeManager.${name} or {}) global_config.my.hosts.${config.my.host}.modules;
  };
}
