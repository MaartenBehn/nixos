{
  # Declarative borg backups.
  #
  #   my.backups.baikal = {
  #     paths = "/var/lib/baikal";          # string or list of strings
  #     group = "baikal";
  #     repos = {
  #       fritz_behns = "/volume1/BackUp/asus_server/baikal";
  #       proxy       = "/backup/baikal";
  #     };
  #   };
  #
  # A repo is either just the external path or an attrset with `externalPath`,
  # `startAt`, `jobName` and `vpn` overrides. Repo keys must be one of the
  # sources below; anything else is rejected by the module system.
  #
  # This file declares the options and resolves them into my.backupJobs,
  # which jobs.nix and permissions.nix consume.
  flake.modules.nixos.server = { lib, config, ... }: let
    inherit (lib) mkOption types;

    sources = {
      proxy = {
        url = "ssh://root@10.0.0.1";
        startAt = "*-*-* 04:50";
      };
      fritz_behns = {
        url = "ssh://Stroby@192.168.178.39";
        startAt = "*-*-* 04:45";
        vpn = "fritz";
      };
      local = {
        url = "";
        startAt = "*-*-* 03:00";
      };
    };

    repoType = types.coercedTo types.str (externalPath: { inherit externalPath; }) (types.submodule {
      options = {
        externalPath = mkOption {
          type = types.str;
          description = "Repository path on the target.";
        };
        startAt = mkOption {
          type = types.nullOr types.str;
          default = null;
          description = "Schedule for this repo; falls back to the backup's, then the source's.";
        };
        jobName = mkOption {
          type = types.nullOr types.str;
          default = null;
          description = "Borg job name; defaults to <source>_<name>.";
        };
        vpn = mkOption {
          type = types.nullOr types.str;
          default = null;
          description = "VPN namespace; defaults to the source's.";
        };
      };
    });

    backupType = types.submodule {
      options = {
        paths = mkOption {
          type = types.coercedTo types.str lib.singleton (types.listOf types.str);
          description = "Local path(s) to back up.";
        };

        group = mkOption {
          type = types.str;
          description = "Group the borg job runs as; must be able to read the paths.";
        };

        startAt = mkOption {
          type = types.nullOr types.str;
          default = null;
          description = "Default schedule for all repos that do not set their own.";
        };

        exclude = mkOption {
          type = types.listOf types.str;
          default = [ ];
          description = "Borg exclude patterns.";
        };

        prune = mkOption {
          type = types.nullOr types.attrs;
          default = null;
          description = "Replaces the default prune settings.";
        };

        repos = mkOption {
          type = types.submodule {
            options = lib.mapAttrs (source: _: mkOption {
              type = types.nullOr repoType;
              default = null;
              description = "Repository on ${source}.";
            }) sources;
          };
          default = { };
          description = "Repos keyed by source.";
        };

        extraSettings = mkOption {
          type = types.attrs;
          default = { };
          description = "Extra options merged into every generated borg job.";
        };

        serviceConfig = mkOption {
          type = types.attrs;
          default = { };
          description = "Extra systemd serviceConfig merged into every generated job unit.";
        };

        jobAfter = mkOption {
          type = types.listOf types.str;
          default = [ ];
          description = "Units every job of this backup is ordered after.";
        };

        jobRequires = mkOption {
          type = types.listOf types.str;
          default = [ ];
          description = "Units every job of this backup requires.";
        };

        permissions = {
          enable = mkOption {
            type = types.bool;
            default = true;
            description = "Run a root oneshot that makes the paths group-readable before each job.";
          };

          mode = mkOption {
            type = types.str;
            default = "g+rX";
            description = "Additive chmod applied recursively (directories get +x, files only if already executable).";
          };

          after = mkOption {
            type = types.listOf types.str;
            default = [ ];
            description = "Units that must finish before the permission fix (e.g. a dump service).";
          };
        };
      };
    };

    resolve = name: e: lib.concatMap (source: let
      repo = e.repos.${source};
      src = sources.${source};
    in lib.optional (repo != null) {
      entry = name;
      inherit source;
      externalPath = repo.externalPath;
      jobName = if repo.jobName != null then repo.jobName else "${source}_${name}";
      repo = src.url + repo.externalPath;
      startAt = lib.findFirst (x: x != null) src.startAt [ repo.startAt e.startAt ];
      vpn = if repo.vpn != null then repo.vpn else src.vpn or null;
    }) (lib.attrNames sources);
  in {
    options.my = {
      backups = mkOption {
        type = types.attrsOf backupType;
        default = { };
        description = "Declarative borg backups.";
      };

      backupJobs = mkOption {
        type = types.listOf types.raw;
        internal = true;
        readOnly = true;
        description = "Resolved borg jobs, one per backup and repo.";
      };
    };

    config.my.backupJobs = lib.concatLists (lib.mapAttrsToList resolve config.my.backups);
  };
}
