{
  # Declarative borg backups.
  #
  #   my.backups.baikal = {
  #     paths = [ "/var/lib/baikal" ];
  #     group = "baikal";
  #     repos = {
  #       fritz_behns = "/volume1/BackUp/asus_server/baikal";
  #       proxy       = "/backup/baikal";
  #     };
  #   };
  #
  # The repo key is the source ("proxy", "fritz_behns" or "local"). Its value is
  # either just the external path or an attrset with `externalPath`, `startAt`,
  # `jobName` and `vpn` overrides.
  #
  # Every job is group-readable before it runs via my.permissions.backupPermissions
  # and remote sources get the correct VPN confinement / failure notifications.
  flake.modules.nixos.server = { lib, config, ... }: let
    cfg = config.my.backups;

    sources = {
      proxy = {
        scheme = "ssh";
        user = "root";
        host = "10.0.0.1";
        defaultStartAt = "*-*-* 04:50";
      };
      fritz_behns = {
        scheme = "ssh";
        user = "Stroby";
        host = "192.168.178.39";
        defaultStartAt = "*-*-* 04:45";
        vpn = "fritz";
      };
      local = {
        defaultStartAt = "*-*-* 03:00";
      };
    };

    repoType = lib.types.submodule {
      options = {
        externalPath = lib.mkOption { type = lib.types.str; };
        startAt = lib.mkOption { type = lib.types.nullOr lib.types.str; default = null; };
        jobName = lib.mkOption { type = lib.types.nullOr lib.types.str; default = null; };
        vpn = lib.mkOption { type = lib.types.nullOr lib.types.str; default = null; };
      };
    };

    backupType = lib.types.submodule {
      options = {
        path = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          description = "A single local path to back up (shortcut for paths).";
        };

        paths = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [];
          description = "Local paths to back up.";
        };

        group = lib.mkOption {
          type = lib.types.str;
          description = "Group the borg job runs as; must be able to read the paths.";
        };

        startAt = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          description = "Default schedule for all repos that do not set their own.";
        };

        exclude = lib.mkOption { type = lib.types.listOf lib.types.str; default = []; };
        prune = lib.mkOption { type = lib.types.nullOr lib.types.attrs; default = null; };

        repos = lib.mkOption {
          type = lib.types.attrsOf (lib.types.either lib.types.str repoType);
          default = {};
          description = "Repos keyed by source (proxy, fritz_behns, local).";
        };

        extraSettings = lib.mkOption {
          type = lib.types.attrs;
          default = {};
          description = "Extra options merged into every generated borg job.";
        };

        serviceConfig = lib.mkOption {
          type = lib.types.attrs;
          default = {};
          description = "Extra systemd serviceConfig merged into every generated job unit.";
        };

        permissionsAfter = lib.mkOption { type = lib.types.listOf lib.types.str; default = []; };
        jobAfter = lib.mkOption { type = lib.types.listOf lib.types.str; default = []; };
        jobRequires = lib.mkOption { type = lib.types.listOf lib.types.str; default = []; };

        autoPermissions = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Generate a root oneshot that makes the paths group-readable before the job runs.";
        };
      };
    };

    normalizeRepo = value:
      if builtins.isString value
      then { externalPath = value; startAt = null; jobName = null; vpn = null; }
      else value;

    defaultSettings = {
      encryption = {
        mode = "repokey-blake2";
        passCommand = "cat ${config.my.secrets."borg_server_passphrase".path}";
      };

      environment.BORG_RSH = "ssh -i ${config.users.users.borg.home}/.ssh/id_ed25519 -o StrictHostKeychecking=no";
      environment.BORG_RELOCATED_REPO_ACCESS_IS_OK = "yes";
      environment.BORG_UNKNOWN_UNENCRYPTED_REPO_ACCESS_IS_OK = "yes";
      user = "borg";
      compression = "auto,zstd";
      startAt = "*-*-* 03:00";
      prune.keep = {
        within = "1d";
        daily = 7;
        weekly = 4;
        monthly = -1;
      };
    };

    entries = lib.mapAttrsToList (name: b: b // { inherit name; }) cfg;

    entryPaths = e: lib.optional (e.path != null) e.path ++ e.paths;

    jobsFor = e: lib.mapAttrsToList (source: raw: let
      repo = normalizeRepo raw;
      src = sources.${source} or (throw "my.backups.${e.name}: unknown source '${source}' (expected proxy, fritz_behns or local)");
      jobName = if repo.jobName != null then repo.jobName else "${source}_${e.name}";
      startAt =
        if repo.startAt != null then repo.startAt
        else if e.startAt != null then e.startAt
        else src.defaultStartAt;
      repoUrl =
        if src ? scheme
        then "${src.scheme}://${src.user}@${src.host}${repo.externalPath}"
        else repo.externalPath;
      vpn = if repo.vpn != null then repo.vpn else (src.vpn or null);
    in {
      inherit jobName startAt repoUrl vpn;
      inherit (e) group exclude prune extraSettings serviceConfig jobAfter jobRequires;
      paths = entryPaths e;
    }) e.repos;

    allJobs = lib.concatMap jobsFor entries;

    mkVpn = vpn:
      lib.optionalAttrs (vpn != null) {
        vpnConfinement = { enable = true; vpnNamespace = vpn; };
      }
      // lib.optionalAttrs (vpn == "fritz") {
        requires = [ "fritz_behns_vpn_check.service" ];
        after = [ "fritz_behns_vpn_check.service" ];
      };

    jobSettings = j:
      defaultSettings
      // {
        inherit (j) group paths;
        repo = j.repoUrl;
        startAt = j.startAt;
      }
      // lib.optionalAttrs (j.exclude != []) { exclude = j.exclude; }
      // lib.optionalAttrs (j.prune != null) { prune = j.prune; }
      // j.extraSettings;

    jobService = j: lib.mkMerge [
      { onFailure = [ "unit-status@%n.service" ]; }
      (mkVpn j.vpn)
      { serviceConfig = j.serviceConfig; }
      (lib.optionalAttrs (j.jobAfter != []) { after = lib.mkAfter j.jobAfter; })
      (lib.optionalAttrs (j.jobRequires != []) { requires = lib.mkAfter j.jobRequires; })
    ];
  in {
    options.my.backups = lib.mkOption {
      type = lib.types.attrsOf backupType;
      default = {};
      description = "Declarative borg backups.";
    };

    config = {
      services.borgbackup.jobs = lib.listToAttrs (map (j: {
        name = j.jobName;
        value = jobSettings j;
      }) allJobs);

      systemd.services = lib.listToAttrs (map (j: {
        name = "borgbackup-job-${j.jobName}";
        value = jobService j;
      }) allJobs);

      my.permissions.backupPermissions = lib.listToAttrs (lib.concatMap (e: let
        jobs = jobsFor e;
      in lib.optional (e.autoPermissions && jobs != []) {
        name = e.name;
        value = {
          inherit (e) group;
          paths = entryPaths e;
          after = e.permissionsAfter;
          jobs = map (j: j.jobName) jobs;
        };
      }) entries);
    };
  };
}
