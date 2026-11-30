{
  flake.modules.nixos.server = { config, lib, pkgs, ... }: let
    default_borg_settings = import ../system/_borg_settings.nix { inherit config; };
    pullMountDir = "/run/borg-pulls/behns_photos";
    repoPath = "/mnt/Data/backups/behns_photos";
    jobName = "behns_photos_pull";
    pullRunner = pkgs.writeShellScript "run-behns-photos-pull" ''
      set -euo pipefail
      cleanup() {
        ${pkgs.fuse3}/bin/fusermount3 -uz ${pullMountDir} 2>/dev/null || true
      }
      trap cleanup EXIT INT TERM

      ${pkgs.fuse3}/bin/fusermount3 -uz ${pullMountDir} 2>/dev/null || true

      # sshfs daemonizes once the FUSE mount is ready unless -f is used;
      # wait up to 10s for the mountpoint to appear and fail if it never mounts.
      ${pkgs.sshfs}/bin/sshfs \
        -o allow_other,default_permissions,ServerAliveInterval=15,ServerAliveCountMax=3,IdentityFile=/home/borg/.ssh/id_ed25519,StrictHostKeychecking=no \
        Stroby@192.168.178.39:/photo ${pullMountDir}

      mounted=0
      for _ in $(seq 1 50); do
        if ${pkgs.util-linux}/bin/findmnt -M ${pullMountDir} >/dev/null 2>&1; then
          mounted=1
          break
        fi
        sleep 0.2
      done

      if [ "$mounted" -ne 1 ]; then
        echo "ERROR: ${pullMountDir} was not mounted by sshfs" >&2
        exit 1
      fi

      export BORG_REPO="${repoPath}"
      export BORG_PASSCOMMAND="cat ${config.my.secrets."borg_server_passphrase".path}"
      export BORG_RSH="ssh -i /home/borg/.ssh/id_ed25519 -o StrictHostKeychecking=no"
      export BORG_RELOCATED_REPO_ACCESS_IS_OK="yes"
      export BORG_UNKNOWN_UNENCRYPTED_REPO_ACCESS_IS_OK="yes"

      if [ ! -f "${repoPath}/config" ]; then
        ${pkgs.borgbackup}/bin/borg init --encryption repokey-blake2 "${repoPath}"
      fi

      archive_name="${config.networking.hostName}-${jobName}-$(date +%Y-%m-%dT%H:%M:%S)"
      ${pkgs.borgbackup}/bin/borg create --compression auto,zstd "${repoPath}::$archive_name" "${pullMountDir}"
      ${pkgs.borgbackup}/bin/borg prune --list --keep-within=1d --keep-daily=7 --keep-weekly=4 --keep-monthly=-1 "${repoPath}"
      ${pkgs.borgbackup}/bin/borg compact "${repoPath}"
    '';
  in {
    programs.fuse = {
      enable = true;
      userAllowOther = true;
    };

    environment.systemPackages = [ pkgs.sshfs pkgs.fuse3 ];

    systemd.tmpfiles.rules = [
      "d /run/borg-pulls 0750 borg media -"
      "z /run/borg-pulls 0750 borg media -"
      "d ${pullMountDir} 0750 borg media -"
      "z ${pullMountDir} 0750 borg media -"
      "d /mnt/Data/backups 0750 borg media -"
      "d ${repoPath} 0750 borg media -"
      "z ${repoPath} 0750 borg media -"
    ];

    services.borgbackup.jobs.${jobName} = default_borg_settings // {
      group = "media";
      repo = repoPath;
      paths = pullMountDir;
      startAt = "*-*-* 05:10";
    };

    systemd.services."borgbackup-job-${jobName}" = {
      vpnConfinement = {
        enable = true;
        vpnNamespace = "fritz";
      };

      onFailure = [ "unit-status@%n.service" ];
      after = [ "systemd-tmpfiles-setup.service" ];

      serviceConfig = {
        PermissionsStartOnly = true;
        ReadWritePaths = [ "/run/borg-pulls" ];
        ExecStartPre = lib.mkForce [];
        ExecStart = lib.mkForce pullRunner;
        ExecStopPost = "-${pkgs.fuse3}/bin/fusermount3 -uz ${pullMountDir}";
      };
    };
  };
}
