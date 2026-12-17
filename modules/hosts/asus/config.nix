{
  flake.modules.nixos.asus = { modulesPath, inputs, lib, config, ... }: {
    
    imports =
      [ (modulesPath + "/installer/scan/not-detected.nix")
        inputs.disko.nixosModules.disko
      ];

    boot.initrd.availableKernelModules = [ "nvme" "xhci_pci" "ahci" "usb_storage" "sd_mod" "rtsx_usb_sdmmc" ];
    boot.initrd.kernelModules = [ ];
    boot.kernelModules = [ "kvm-amd" "tcp_bbr" ];
    boot.extraModulePackages = [ ];

    fileSystems."/nix".neededForBoot = true;
    fileSystems."/persistent".neededForBoot = true;

    fileSystems."/mnt/Data" = {
        device = "/dev/disk/by-uuid/3d984e59-b783-45f6-b58c-ab2d6a03126d";
        fsType = "ext4";
    };

    disko.devices = {
      nodev."/" = {
        fsType = "tmpfs";
        mountOptions = [
          "size=4G"
          "mode=755"
        ];
      };

      disk.main = {
        device = "/dev/disk/by-id/nvme-SAMSUNG_MZVLB1T0HALR-00000_S3W6NX0M827190";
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
                mountOptions = [ "fmask=0077" "dmask=0077" ];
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
                    mountOptions = [ "subvol=persistent" "noatime" ];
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

    preservation = {
      enable = true;

      preserveAt."/persistent".users = lib.mkForce { };

      preserveAt."/persistent".directories = [
        {
          directory = "/home/stroby";
          user = "stroby";
          group = "users";
          mode = "0700";
        }

        {
          directory = "/root";
          user = "root";
          group = "root";
          mode = "0700";
        }

        #"/etc/ssh"
      ];
    };

    networking.useDHCP = lib.mkDefault true;

    # BBR + fq improves throughput and resilience on the lossy WiFi/home uplink
    # that carries public traffic (Jellyfin downloads included) via WireGuard.
    boot.kernel.sysctl = {
      "net.core.default_qdisc" = "fq";
      "net.ipv4.tcp_congestion_control" = "bbr";
    };

    nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
    hardware.cpu.amd.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
  };

  flake.modules.nixos.asus_kernel_crashes = { pkgs, ... }: {
    boot.kernel.sysctl = {
      "kernel.panic" = 10;                   # Reboot 10 seconds after a panic
      "kernel.panic_on_oops" = 1;            # Panic immediately on an oops
      "kernel.hung_task_timeout_secs" = 120; # Trigger panic if a task hangs >2min
    };

    boot.extraModprobeConfig = ''
      options iwlwifi power_save=0 uapsd_disable=1
    '';

    boot.loader.systemd-boot.memtest86.enable = true;
  };
  
  my.hosts.asus = {
    modules = [
      "core"
      "asus"
      "asus_kernel_crashes"
      "keep_on_with_closed_lid"
      "battery"
      "battery-server-notifications"
      "server"
      "server_base"
      "server_ssh"
      "cli"
      "postgres"
      "yt-dlp"
    ];

    local_ip = "192.168.0.97";
    domains.public = "stroby.org"; 
    domains.local = "local.stroby.org";
    build = {
      remote_worker = true;
      maxJobs = 1;
      speedFactor = 1;
      supportedFeatures = [ "kvm" "nixos-test" ];
      cores = 8;
    };
  };
}
