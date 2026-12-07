{
  flake.modules.nixos.docker = { pkgs, config, ... }:
  {
    users.users.${config.my.username}.extraGroups = [ "docker" ];
    virtualisation.docker.enable = true;

    environment.systemPackages = with pkgs; [
      lazydocker
    ];
  };
}
