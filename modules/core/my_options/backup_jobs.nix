{
  # Turns my.backupJobs into services.borgbackup.jobs and tweaks their units.
  flake.modules.nixos.server = { lib, config, ... }: let
    inherit (lib) mkDefault;

    # Extra unit each VPN needs before a job may start.
    vpnChecks = {
      fritz = "fritz_behns_vpn_check.service";
    };

    # mkDefault so anything in extraSettings wins without mkForce.
    defaults = {
      user = mkDefault "borg";
      compression = mkDefault "auto,zstd";
      encryption = {
        mode = mkDefault "repokey-blake2";
        passCommand = mkDefault "cat ${config.my.secrets."borg_server_passphrase".path}";
      };
      environment = {
        BORG_RSH = mkDefault "ssh -i ${config.users.users.borg.home}/.ssh/id_ed25519 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null";
        BORG_RELOCATED_REPO_ACCESS_IS_OK = mkDefault "yes";
        BORG_UNKNOWN_UNENCRYPTED_REPO_ACCESS_IS_OK = mkDefault "yes";
      };
      # Whole attrset at default priority, so a custom prune replaces it.
      prune.keep = mkDefault {
        within = "1d";
        daily = 7;
        weekly = 4;
        monthly = -1;
      };
    };

    jobConfig = j: let
      e = config.my.backups.${j.entry};
    in lib.mkMerge [
      defaults
      {
        inherit (e) group paths exclude;
        inherit (j) repo startAt;
      }
      (lib.mkIf (e.prune != null) { inherit (e) prune; })
      e.extraSettings
    ];

    jobUnit = j: let
      e = config.my.backups.${j.entry};
      check = if j.vpn != null then vpnChecks.${j.vpn} or null else null;
    in lib.mkMerge [
      {
        onFailure = [ "unit-status@%n.service" ];
        after = e.jobAfter;
        requires = e.jobRequires;
        inherit (e) serviceConfig;
      }
      (lib.mkIf (j.vpn != null) {
        vpnConfinement = {
          enable = true;
          vpnNamespace = j.vpn;
        };
      })
      (lib.mkIf (check != null) {
        requires = [ check ];
        after = [ check ];
      })
    ];

    forJobs = f: lib.listToAttrs (map f config.my.backupJobs);
  in {
    config = {
      services.borgbackup.jobs = forJobs (j: lib.nameValuePair j.jobName (jobConfig j));
      systemd.services = forJobs (j: lib.nameValuePair "borgbackup-job-${j.jobName}" (jobUnit j));
    };
  };
}
