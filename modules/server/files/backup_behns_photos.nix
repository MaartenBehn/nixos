{
  flake.modules.nixos.server = { config, ... }: let
    srcDir = "/mnt/Data/media/behns_fotos";
    repoPath = "/mnt/Data/backups/behns_photos";
  in {
    systemd.tmpfiles.rules = [
      "d /mnt/Data/backups 2770 borg media -"
      "d ${repoPath} 2770 borg media -"
      "z ${repoPath} 2770 borg media -"
    ];

    my.backups.behns_photos = {
      paths = [ srcDir ];
      group = "media";
      exclude = [
        "*/@eaDir"
        "*/.thumbnails"
        "*.tmp"
        "*/.stignore"
        "*/.stfolder"
        "*/.DS_Store"
      ];
      # The photo tree is large and managed by the media group already; skip the
      # recursive permission fixup so backups do not walk the whole library.
      autoPermissions = false;
      serviceConfig = {
        ReadWritePaths = [ srcDir repoPath ];
        UMask = "0007";
      };
      jobAfter = [ "systemd-tmpfiles-setup.service" ];
      repos.local = {
        jobName = "behns_photos";
        externalPath = repoPath;
        startAt = "*-*-* 05:10";
      };
    };
  };
}
