{
  flake.modules.nixos.server = { lib, config, pkgs, ... }: let
    cfg = config.my.permissions;

    dataGroupType = lib.types.submodule ({ name, ... }: {
      options = {
        path = lib.mkOption {
          type = lib.types.str;
          description = "Directory that holds the shared data.";
        };

        group = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          description = "Group that owns the data. Defaults to the attribute name.";
        };

        owner = lib.mkOption {
          type = lib.types.str;
          default = "root";
          description = "Owner of the data directory.";
        };

        dirMode = lib.mkOption {
          type = lib.types.str;
          default = "2770";
          description = "Mode of the data directory (setgid by default so new entries inherit the group).";
        };

        acl = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = "rwx";
          description = "Group ACL granted on the directory and inherited as a default ACL.";
        };

        accessAcl = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Also apply the group ACL recursively to all existing entries (migration helper).";
        };

        recursive = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Recursively normalise ownership/mode of the existing tree on every activation.";
        };

        umask = lib.mkOption {
          type = lib.types.str;
          default = "0027";
          description = "UMask applied to every writer service.";
        };

        writers = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [];
          description = "Systemd services that write into this directory. They get the group and UMask.";
        };

        members = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [];
          description = "Extra users/services to add to the group.";
        };
      };
    });

    backupType = lib.types.submodule {
      options = {
        paths = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          description = "Paths that must be group-readable for the backup.";
        };

        group = lib.mkOption {
          type = lib.types.str;
          description = "Group the borg job runs as and that must be able to read the paths.";
        };

        mode = lib.mkOption {
          type = lib.types.str;
          default = "g+rX";
          description = "Additive chmod applied recursively (directories get +x, files only if already executable).";
        };

        jobs = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [];
          description = "Borg job names (without the borgbackup-job- prefix) that depend on these permissions.";
        };

        after = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [];
          description = "Units that must finish before the permission fix (e.g. a dump service).";
        };
      };
    };

    dataGroups = lib.mapAttrsToList (name: g: let
      group = if g.group != null then g.group else name;
    in g // { inherit name group; }) cfg.dataGroups;

    backups = lib.mapAttrsToList (name: b: b // { inherit name; }) cfg.backupPermissions;

    dataRules = lib.concatMap (g:
      [ "d ${g.path} ${g.dirMode} ${g.owner} ${g.group} -" ]
      ++ lib.optional (g.acl != null)
        "a+ ${g.path} - - - - d:g::${g.acl},d:g:${g.group}:${g.acl},d:m::${g.acl},d:o::---"
      ++ lib.optional (g.acl != null && g.accessAcl)
        "A+ ${g.path} - - - - g:${g.group}:${g.acl}"
      ++ lib.optional g.recursive
        "Z ${g.path} ${g.dirMode} ${g.owner} ${g.group} -"
    ) dataGroups;

    groupDefs = lib.mkMerge (
      map (g: { ${g.group} = { members = lib.mkAfter g.members; }; }) dataGroups
      ++ map (b: { ${b.group} = {}; }) backups
    );

    writerDefs = lib.mkMerge (lib.concatMap (g:
      map (w: {
        ${w}.serviceConfig = {
          UMask = lib.mkForce g.umask;
          SupplementaryGroups = lib.mkAfter [ g.group ];
        };
      }) g.writers
    ) dataGroups);

    backupScript = b: ''
      set -eu
      ${lib.concatMapStringsSep "\n" (p: ''
        if [ -e ${lib.escapeShellArg p} ]; then
          ${pkgs.coreutils}/bin/chgrp -R ${lib.escapeShellArg b.group} ${lib.escapeShellArg p}
          ${pkgs.coreutils}/bin/chmod -R ${b.mode} ${lib.escapeShellArg p}
        fi
      '') b.paths}
    '';

    backupFixDefs = lib.mkMerge (map (b: {
      "backup-perms-${b.name}" = {
        description = "Make ${b.name} data readable for borg backups";
        path = [ pkgs.coreutils ];
        serviceConfig.Type = "oneshot";
        script = backupScript b;
        after = b.after;
        requires = b.after;
      };
    }) backups);

    backupJobDefs = lib.mkMerge (lib.concatMap (b:
      map (job: {
        "borgbackup-job-${job}" = {
          requires = lib.mkAfter [ "backup-perms-${b.name}.service" ];
          after = lib.mkAfter [ "backup-perms-${b.name}.service" ];
        };
      }) b.jobs
    ) backups);
  in {
    options.my.permissions = {
      dataGroups = lib.mkOption {
        type = lib.types.attrsOf dataGroupType;
        default = {};
        description = "Shared data directories with an owning group, ACLs and writer services.";
      };

      backupPermissions = lib.mkOption {
        type = lib.types.attrsOf backupType;
        default = {};
        description = "Directories that must be made group-readable before a borg backup runs.";
      };
    };

    config = {
      users.groups = groupDefs;
      systemd.tmpfiles.rules = dataRules;
      systemd.services = lib.mkMerge [ writerDefs backupFixDefs backupJobDefs ];
    };
  };
}
