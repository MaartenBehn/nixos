{
  flake.modules.nixos.core = { pkgs, lib, config, ... }: {
    boot.loader.systemd-boot.enable = config.my.host != "wsl";
    boot.loader.efi.canTouchEfiVariables = true;
    boot.loader.systemd-boot.configurationLimit = 20;
    boot.kernelPackages = lib.mkDefault pkgs.linuxPackages_zen;
    boot.supportedFilesystems = [ "ntfs" ];

    boot.loader.timeout = lib.mkDefault 15;
  };
}
