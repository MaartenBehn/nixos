{ self, ... }: {

  my.secrets.iso."iso_stroby_ssh_private_key" = {
    bitwarden = { name = "Iso"; field = "private_key"; };
    path = "/home/<username>/.ssh/id_ed25519";
    owner = "<username>";
  };

  my.secrets.iso."iso_stroby_ssh_key_public_key" = {
    bitwarden = { name = "Iso"; field = "public_key"; };
    path = "/home/<username>/.ssh/id_ed25519.pub";
    owner = "<username>";
  };

  flake.modules.nixos.core = { config, ... }: {
    users.users.${config.username}.openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIBi3jcEu+fWpDcaRndwRZrg0LVtXSaCFhxcyS4AIHOOJ stroby@nixos"
    ];
  };

  flake.modules.nixos.iso = { modulesPath, pkgs, lib, config, ... }: {
    imports = [
      "${toString modulesPath}/installer/cd-dvd/installation-cd-base.nix"
    ];

    boot.kernelPackages = lib.mkForce pkgs.linuxPackages;

    # Override core settings not applicable to an ISO installer image
    boot.loader.systemd-boot.enable = lib.mkForce false;
    boot.loader.efi.canTouchEfiVariables = lib.mkForce false;

    # Autologin as the configured user
    services.displayManager.autoLogin = {
      enable = true;
      user = config.username;
    };
    services.getty.autologinUser = lib.mkForce config.username;

    # Make sure wheel user can use sudo without password on live ISO
    security.sudo.wheelNeedsPassword = false;

    # Copy flake source into a writable /root/nixos directory on live ISO boot
    system.activationScripts.copyNixosConfig = ''
      if [ ! -e /root/nixos ]; then
        mkdir -p /root
        cp -r ${self} /root/nixos
        chmod -R u+w /root/nixos
      fi
    '';
  };

  flake.modules.homeManager.iso = {
    home.sessionVariables.terminal = "kitty";
  };

  hosts.iso = {
    username = "root";

    modules = [
      "core"
      "iso"
      "networking"
      "bluetooth"
      "battery"
      "cli"
      "fix_tpm2"
    ];

    local_ip = "127.0.0.1";

    build = {
      remote = false;
      maxJobs = 10;
      speedFactor = 1;
      supportedFeatures = [ "kvm" "nixos-test" ];
      cores = {
        big-parallel = 4;
        base = 8;
      };
    };
  };

  perSystem = {
    packages.iso = self.nixosConfigurations.iso.config.system.build.isoImage;
  };
}
