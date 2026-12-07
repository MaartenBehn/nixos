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

    update_builders = pkgs.writeShellScript "update-active-builders" ''
      active_builders=""

      check_worker() {
        local ip="$1"
        local system="$2"
        local maxJobs="$3"
        local speedFactor="$4"
        local features="$5"

        # Check port 22 with a 1-second timeout
        if ${pkgs.netcat}/bin/nc -z -w 1 "$ip" 22 >/dev/null 2>&1; then
          # Clean layout: URI | System | IdentityFile | MaxJobs | SpeedFactor | Features
          local spec="ssh://remote_build@$ip $system /root/.ssh/remote_build $maxJobs $speedFactor $features"
          if [ -z "$active_builders" ]; then
            active_builders="$spec"
          else
            active_builders="$active_builders;$spec"
          fi
        fi
      }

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
