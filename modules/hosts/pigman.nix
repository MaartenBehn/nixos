{ inputs, ... }: {
  my.secrets.pigman."pigman_host_ssh_private_key" = {
    bitwarden = { name = "Pigman Host"; field = "private_key"; };
    path = "/etc/ssh/ssh_host_ed25519_key";
    owner = "root";
    neededForUsers = true;
  };

  my.secrets.pigman."pigman_host_ssh_public_key" = {
    bitwarden = { name = "Pigman Host"; field = "public_key"; };
    path = "/etc/ssh/ssh_host_ed25519_key.pub";
    owner = "root";
    neededForUsers = true;
  };

  my.secrets.pigman."pigman_host_rsa_ssh_private_key" = {
    bitwarden = { name = "Pigman Host rsa"; field = "private_key"; };
    path = "/etc/ssh/ssh_host_rsa_key";
    owner = "root";
    neededForUsers = true;
  };

  my.secrets.pigman."pigman_host_rsa_ssh_public_key" = {
    bitwarden = { name = "Pigman Host rsa"; field = "public_key"; };
    path = "/etc/ssh/ssh_host_rsa_key.pub";
    owner = "root";
    neededForUsers = true;
  };

  my.secrets.pigman."pigman_stroby_ssh_private_key" = {
    bitwarden = { name = "Pigman Stroby"; field = "private_key"; };
    path = "/home/<username>/.ssh/id_ed25519";
    owner = "<username>";
  };

  my.secrets.pigman."pigman_stroby_ssh_public_key" = {
    bitwarden = { name = "Pigman Stroby"; field = "public_key"; };
    path = "/home/<username>/.ssh/id_ed25519.pub";
    owner = "<username>";
  };

  flake.modules.nixos.core = { config, ... }: {
    users.users.${config.username}.openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGsrf+xBWKIdaKHDmXVXREFWCw7TNNzHgGgCdYYsI08i stroby@nixos"
    ];
  };

  my.secrets.pigman."pigman_root_hashed_password" = {
    bitwarden = { name = "Pigman Login"; field = "hashed_password"; };
    owner = "root";
    neededForUsers = true;
  };

  my.secrets.pigman."pigman_stroby_hashed_password" = {
    bitwarden = { name = "Pigman Login"; field = "hashed_password"; };
    owner = "<username>";
    neededForUsers = true;
  };
  
  flake.modules.nixos.pigman = { modulesPath, lib, config, pkgs, ... }: {
    imports = [
      (modulesPath + "/installer/scan/not-detected.nix")
      inputs.disko.nixosModules.disko
    ];

    boot.initrd.availableKernelModules = [ "xhci_pci" "ahci" "usb_storage" "usbhid" "sd_mod" "sr_mod" ];
    boot.initrd.kernelModules = [ ];
    boot.kernelModules = [ "kvm-amd" ];
    boot.extraModulePackages = [ ];

    fileSystems."/nix".neededForBoot = true;
    fileSystems."/persistent".neededForBoot = true;

    disko.devices = {
      nodev = {
        "/" = {
          fsType = "tmpfs";
          mountOptions = [
            "size=4G"
            "mode=755"
          ];
        };
      };

      disk = {
        main = {
          device = "/dev/disk/by-id/ata-Samsung_SSD_850_EVO_250GB_S2R6NX0J632695T";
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
                size = "16G";
                content = {
                  type = "swap";
                  resumeDevice = true;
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

        data0 = {
          device = "/dev/disk/by-id/ata-APPLE_HDD_HTS545050A7E362_TNS519GY0ZUSRG";
          type = "disk";
          content = {
            type = "gpt";
            partitions = {
              data0 = {
                size = "100%";
                content = {
                  type = "filesystem";
                  format = "ext4";
                  mountpoint = "/mnt/Data0";
                };
              };
            };
          };
        };

        data1 = {
          device = "/dev/disk/by-id/ata-ST1000DM003-1ER162_Z4YEP8YA";
          type = "disk";
          content = {
            type = "gpt";
            partitions = {
              data1 = {
                size = "100%";
                content = {
                  type = "filesystem";
                  format = "ext4";
                  mountpoint = "/mnt/Data1";
                };
              };
            };
          };
        };
      };
    };

    preservation.enable = true;

    # Enables DHCP on each ethernet and wireless interface.
    networking.useDHCP = lib.mkDefault true;

    nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
    hardware.cpu.amd.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;

    boot.kernelPackages = pkgs.linuxPackages_6_12;
    hardware.nvidia.package = lib.mkForce config.boot.kernelPackages.nvidiaPackages.legacy_580;

    users.users.root.hashedPasswordFile = config.sops.secrets.pigman_root_hashed_password.path;
    users.users.${config.username}.hashedPasswordFile = config.sops.secrets.pigman_stroby_hashed_password.path;

    sops.age.keyFile = lib.mkForce "/persistent/var/lib/sops-nix/key.txt";

    preservation.preserveAt."/persistent" = {
      users.${config.username} = {
        directories = [
          {
            directory = ".ssh";
            mode = "0700";
          }
        ];
      };
    };
  };

  flake.modules.homeManager.pigman = {
    home.sessionVariables.terminal = "kitty";
  };

  hosts.pigman = {
    modules = [
      "core"
      "pigman"
      "networking"
      "networking_vpn"
      "cli"
      "nvidia"
      "server_base"
      "server_ssh"
      #"server_ollama"
      "fix_tpm2" 
    ];

    local_ip = "192.168.0.8";
    domains.public = null; 
    domains.local = "local";
    build = {
      remote_worker = false;
      maxJobs = 3;
      speedFactor = 2;
      supportedFeatures = [ "kvm" "nixos-test" "big-parallel" "nvidia-gpu" ];
      cores = 12;
    };
  };
}
