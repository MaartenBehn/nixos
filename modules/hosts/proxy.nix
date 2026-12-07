{ inputs, ... }: {
  flake.modules.nixos.proxy = { modulesPath, lib, config, pkgs, ... }: {
    imports = [
      (modulesPath + "/profiles/qemu-guest.nix")
      inputs.disko.nixosModules.disko
    ];

    nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";

    disko.devices = {
      disk.main = {
        device = "/dev/sda";
        type = "disk";
        content = {
          type = "gpt";
          partitions = {
            boot = {
              name = "boot";
              size = "1M";
              type = "EF02"; # BIOS boot partition
            };
            esp = {
              name = "ESP";
              size = "500M";
              type = "EF00";
              content = {
                type = "filesystem";
                format = "vfat";
                mountpoint = "/boot";
                mountOptions = [ "fmask=0022" "dmask=0022" ];
              };
            };
            root = {
              name = "root";
              size = "100%";
              content = {
                type = "filesystem";
                format = "ext4";
                mountpoint = "/";
              };
            };
          };
        };
      };
    };

    # Keep eth0 naming on Hetzner VPS for WireGuard DNAT rules
    networking.usePredictableInterfaceNames = false;
    networking.useDHCP = lib.mkDefault true;

    services.openssh = {
      enable = true;
      settings = {
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;
        PermitRootLogin = "prohibit-password";
      };
    };

    # Allow SSH as root (used by `ssh proxy`, `ssh proxy-private`, and borgbackup from asus)
    users.users.root.openssh.authorizedKeys.keys =
      config.users.users.${config.my.username}.openssh.authorizedKeys.keys;

    # Needed for borgbackup jobs on asus backing up to ssh://root@10.0.0.1/backup/...
    environment.systemPackages = [ pkgs.borgbackup ];
  };

  my.hosts.proxy = {
    username = "root";

    modules = [
      "core"
      "proxy"
      "cli"
    ];

    local_ip = "138.199.203.38";
  };
}
