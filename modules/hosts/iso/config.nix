{ self, ... }: {

  my.secrets.iso."iso_stroby_ssh_private_key" = {
    bitwarden = { name = "Iso"; field = "private_key"; };
    path = "/root/.ssh/id_ed25519";
    owner = "root";
  };

  my.secrets.iso."iso_stroby_ssh_key_public_key" = {
    bitwarden = { name = "Iso"; field = "public_key"; };
    path = "/root/.ssh/id_ed25519.pub";
    owner = "root";
  };

  flake.modules.nixos.core = { config, ... }: {
    users.users.${config.my.username}.openssh.authorizedKeys.keys = [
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

    # Allow working on the live ISO remotely. The root authorized key comes
    # from flake.modules.nixos.core above (config.my.username = "root").
    services.openssh = {
      enable = true;
      settings = {
        PermitRootLogin = "prohibit-password";
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;
      };
    };

    # Autologin as the configured user
    services.displayManager.autoLogin = {
      enable = true;
      user = config.my.username;
    };
    services.getty.autologinUser = lib.mkForce config.my.username;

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

  my.hosts.iso = {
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
      remote_worker = false;
      maxJobs = 20;
      speedFactor = 1;
      supportedFeatures = [ "kvm" "nixos-test" ];
      cores = 16;
    };
  };

  perSystem = {
    packages.iso = self.nixosConfigurations.iso.config.system.build.isoImage;
  };
}
