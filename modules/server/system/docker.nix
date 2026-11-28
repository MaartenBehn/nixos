{
  flake.modules.nixos.docker = { pkgs, config, ... }:
  {
    users.users.${config.username}.extraGroups = [ "docker" ];
    virtualisation.docker.enable = true;

    environment.systemPackages = with pkgs; [
      lazydocker
    ];
  };
}
