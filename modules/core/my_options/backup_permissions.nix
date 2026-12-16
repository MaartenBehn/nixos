{
  # Before each borg job runs, a root oneshot makes the backup's paths
  # readable for the job's group (my.backups.<name>.permissions).
  flake.modules.nixos.server = { lib, config, pkgs, ... }: let
    jobsOf = name:
      map (j: j.jobName) (lib.filter (j: j.entry == name) config.my.backupJobs);

    active = lib.filterAttrs
      (name: e: e.permissions.enable && jobsOf name != [ ])
      config.my.backups;

    permUnit = name: e: {
      description = "Make ${name} data readable for borg backups";
      path = [ pkgs.coreutils ];
      serviceConfig.Type = "oneshot";
      after = lib.unique (e.jobAfter ++ e.jobRequires);
      requires = e.jobRequires;
      script = ''
        for p in ${lib.escapeShellArgs e.paths}; do
          if [ -e "$p" ]; then
            chgrp -R ${lib.escapeShellArg e.group} "$p"
            chmod -R ${lib.escapeShellArg e.permissions.mode} "$p"
          fi
        done
      '';
    };

    unitsFor = name: e: let
      unit = "backup-perms-${name}";
    in {
      ${unit} = permUnit name e;
    } // lib.genAttrs (map (j: "borgbackup-job-${j}") (jobsOf name)) (_: {
      requires = [ "${unit}.service" ];
      after = [ "${unit}.service" ];
    });
  in {
    config.systemd.services = lib.mkMerge (lib.mapAttrsToList unitsFor active);
  };
}
