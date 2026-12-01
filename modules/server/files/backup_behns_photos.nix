{
  flake.modules.nixos.server = { config, lib, pkgs, ... }: let
    default_borg_settings = import ../system/_borg_settings.nix { inherit config; };
    srcDir = "/mnt/Data/media/behns_fotos";
    repoPath = "/mnt/Data/backups/behns_photos";
    jobName = "behns_photos";
  in {
    systemd.tmpfiles.rules = [
      "d /mnt/Data/backups 2770 borg media -"
      "d ${repoPath} 2770 borg media -"
      "z ${repoPath} 2770 borg media -"
    ];

    services.borgbackup.jobs.${jobName} = default_borg_settings // {
      group = "media";
      repo = repoPath;
      paths = srcDir;
      startAt = "*-*-* 05:10";
      exclude = [
        "*/@eaDir"
        "*/.thumbnails"
        "*.tmp"
        "*/.stignore"
        "*/.stfolder"
        "*/.DS_Store"
      ];
    };

    systemd.services."borgbackup-job-${jobName}" = {
      vpnConfinement = {
        enable = true;
        vpnNamespace = "fritz";
      };

      onFailure = [ "unit-status@%n.service" ];
      after = [ "systemd-tmpfiles-setup.service" ];

      serviceConfig = {
        ReadWritePaths = [
          srcDir
          repoPath
        ];
        UMask = "0007";
      };
    };
  };
}
