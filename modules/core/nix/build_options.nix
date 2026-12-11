{ config, ... }: let 
  global_config = config;
in {
  my.secrets.core."remote_build_private_key" = {
    bitwarden = { name = "Remote Build"; field = "private_key"; };
    path = "/root/.ssh/remote_build";
    owner = "root";
  };

  flake.modules.nixos.core = { pkgs, config, lib, ... }: let 
    remote_hosts = lib.filterAttrs (name: host: name != config.my.host && (host.build.remote_worker or false)) global_config.my.hosts;

    update_builders = pkgs.writeScript "update-active-builders" #fish
    ''
      #!${pkgs.fish}/bin/fish
      set -g active_builders ""

      function check_worker
        set -l ip $argv[1]
        set -l system $argv[2]
        set -l maxJobs $argv[3]
        set -l speedFactor $argv[4]
        set -l features $argv[5]

        # Check port 22 with a 1-second timeout
        if ${pkgs.netcat}/bin/nc -z -w 1 "$ip" 22 >/dev/null 2>&1
          # Clean layout: URI | System | IdentityFile | MaxJobs | SpeedFactor | Features
          set -l spec "ssh://remote_build@$ip $system /root/.ssh/remote_build $maxJobs $speedFactor $features"
          if test -z "$active_builders"
            set -g active_builders "$spec"
          else
            set -g active_builders "$active_builders;$spec"
          end
        end
      end

      ${lib.concatStringsSep "\n" (lib.mapAttrsToList (name: host: ''
        check_worker "${host.local_ip}" "${host.system}" "${toString host.build.maxJobs}" "${toString host.build.speedFactor}" "${lib.concatStringsSep "," host.build.supportedFeatures}"
      '') remote_hosts)}

      mkdir -p /run/nix
      echo "$active_builders" > /run/nix/active_builders
    '';  
    in {
    
    users.users.remote_build = lib.mkIf config.my.build.remote_worker {
      isSystemUser = true;
      group = "remote_build";
      useDefaultShell = true;
      home = "/var/lib/remote_build";
      createHome = true;

      openssh.authorizedKeys.keys = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPOxQgAfy9F0E+B3ofIvIdWzZdB6VuXzOn4NEDWSaVnF remote_build@nixos"
      ];
    };
    users.groups.remote_build = lib.mkIf config.my.build.remote_worker {};
    nix.settings.trusted-users = lib.mkIf config.my.build.remote_worker [ "remote_build" ];
    
    nix.distributedBuilds = true;
    nix.settings.builders-use-substitutes = true;

    # nix.extraOptions = ''
    #  builders = @/run/nix/active_builders
    #'';

    system.activationScripts.updateBuilders = {
      text = "${update_builders}";
    };

    systemd.services.update-active-builders = {
      description = "Update active Nix remote builders";
      script = "${update_builders}";
      serviceConfig.Type = "oneshot";
    };

    systemd.timers.update-active-builders = {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnBootSec = "30s";
        OnUnitActiveSec = "5min";
      };
    };
   
    nix.settings = {
      cores = config.my.build.cores;
      max-jobs = config.my.build.maxJobs;
      system-features = config.my.build.supportedFeatures;
      sandbox = false;
    };
  };
}
