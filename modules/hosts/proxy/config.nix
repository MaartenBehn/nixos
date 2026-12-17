{ inputs, ... }: {


  flake.modules.nixos.proxy = { modulesPath, lib, config, pkgs, ... }: {
    imports = [
      (modulesPath + "/profiles/qemu-guest.nix")
      inputs.disko.nixosModules.disko
    ];

    nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";

    boot.loader.systemd-boot.enable = lib.mkForce false;
    boot.loader.efi.canTouchEfiVariables = lib.mkForce false;
    boot.loader.grub = {
      enable = true;
      efiSupport = false;
    };

    fileSystems."/nix".neededForBoot = true;
    fileSystems."/persistent".neededForBoot = true;

    disko.devices = {
      nodev = {
        "/" = {
          fsType = "tmpfs";
          mountOptions = [
            "size=2G"
            "mode=755"
          ];
        };
      };

      disk.main = {
        device = "/dev/disk/by-id/scsi-0QEMU_QEMU_HARDDISK_100985082";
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
              swap = {
                size = "4G";
                content = {
                  type = "swap";
                };
              };
              root = {
                name = "root";
                size = "100%";
                content = {
                  type = "btrfs";
                  extraArgs = [ "-f" ];
                  subvolumes = {
                    "/persistent" = {
                      mountOptions = [ "subvol=persistent" "compress=zstd" "noatime" ];
                      mountpoint = "/persistent";
                    };
                    "/nix" = {
                      mountOptions = [ "subvol=nix" "compress=zstd" "noatime" ];
                      mountpoint = "/nix";
                    };
                  };
                };
              };
            };
          };
      };
    };

    # Keep eth0 naming on Hetzner VPS for WireGuard DNAT rules
    networking.usePredictableInterfaceNames = false;
    networking.useDHCP = lib.mkDefault true;

    # Hetzner does not expose ipv6 over DHCP
    networking.interfaces.eth0.ipv6.addresses = [
      {
        address = "2a01:4f8:1c1b:59c7::1";
        prefixLength = 64;
      }
    ];
    networking.interfaces.eth0.ipv6.routes = [
      {
        address = "::";
        prefixLength = 0;
        via = "fe80::1";
      }
    ];

    services.openssh = {
      enable = true;
      settings = {
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;
        PermitRootLogin = "prohibit-password";
      };
    };

    preservation = {
      enable = true;

      preserveAt."/persistent".directories = [
        "/backup" 
      ];
    };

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
