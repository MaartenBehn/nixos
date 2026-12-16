{

  my.secrets.server = {
    gitlab_active_record_primary_key = { 
      bitwarden = { name = "Gitlab"; field = "activeRecordPrimaryKey"; };
      owner = "gitlab";  
    };

    gitlab_active_record_deterministic_key = { 
      bitwarden = { name = "Gitlab"; field = "activeRecordDeterministicKey"; };
      owner = "gitlab";  
    };

    gitlab_active_record_salt = { 
      bitwarden = { name = "Gitlab"; field = "activeRecordSalt"; };
      owner = "gitlab";  
    };

    gitlab_secret = { 
      bitwarden = { name = "Gitlab"; field = "secret"; };
      owner = "gitlab";  
    };

    gitlab_opt = { 
      bitwarden = { name = "Gitlab"; field = "opt"; };
      owner = "gitlab";  
    };

    gitlab_db = { 
      bitwarden = { name = "Gitlab"; field = "db"; };
      owner = "gitlab";  
    };

    gitlab_jws = { 
      bitwarden = { name = "Gitlab"; field = "jws"; };
      owner = "gitlab";  
    };

    gitlab_database_password = { 
      bitwarden = { name = "Gitlab"; field = "databasePassword"; };
      owner = "gitlab";  
    };

    gitlab_root_password = { 
      bitwarden = { name = "Gitlab"; field = "password"; };
      owner = "gitlab";  
    };

    gitlab_smtp_pw = { 
      bitwarden = { name = "Vaultwarden"; field = "mail_password"; };
      owner = "gitlab"; 
    };

    gitlab_mail_pw = { 
      bitwarden = { name = "Vaultwarden"; field = "mail_password"; };
      owner = "maddy"; 
    };
  };

  flake.modules.nixos.server = { pkgs, config, lib, ... }: let
    # Exit 1 skips the backup when one completed within the last 6 hours.
    gitlabBackupStale = pkgs.writeShellScript "gitlab-backup-stale" ''
      dir=${lib.escapeShellArg "${config.services.gitlab.statePath}/backup"}
      if [ -d "$dir" ] && [ -n "$(${pkgs.findutils}/bin/find "$dir" -maxdepth 1 -type f -name '*_gitlab_backup.tar' -mmin -360 -print -quit)" ]; then
        exit 1
      fi
      exit 0
    '';
  in {
  
    services.maddy = {
      ensureAccounts = [
        "git@${config.services.maddy.primaryDomain}"
      ];
      ensureCredentials = {
        "git@${config.services.maddy.primaryDomain}".passwordFile = config.my.secrets.gitlab_mail_pw.path;
      };
    };

    services.gitlab = {
      enable = true;
      databasePasswordFile = config.my.secrets.gitlab_database_password.path;
      secrets = {
        secretFile                       = config.my.secrets.gitlab_secret.path;
        otpFile                          = config.my.secrets.gitlab_opt.path;
        dbFile                           = config.my.secrets.gitlab_db.path;
        jwsFile                          = config.my.secrets.gitlab_jws.path;
        activeRecordPrimaryKeyFile       = config.my.secrets.gitlab_active_record_primary_key.path;
        activeRecordDeterministicKeyFile = config.my.secrets.gitlab_active_record_deterministic_key.path;
        activeRecordSaltFile             = config.my.secrets.gitlab_active_record_salt.path;
      };

      https = true;
      host = "git.${config.my.domains.public}";
      port = 443;
      user = "gitlab";
      group = "gitlab";

      smtp = {
        enable = true;
        address = "127.0.0.1";
        port = 587;
        domain = config.services.maddy.primaryDomain; 
        username = "git@${config.services.maddy.primaryDomain}";
        passwordFile = config.my.secrets.gitlab_smtp_pw.path; 
      };

      initialRootEmail = "admin@${config.services.maddy.primaryDomain}";
      initialRootPasswordFile = config.my.secrets.gitlab_root_password.path;

      puma = {
        workers = 0;     # 0 disables clustered workers (saves hundreds of MB; fine for low traffic)
        threadsMin = 1;  # Lower thread count reduces memory and GIL contention
        threadsMax = 2;  # Default is often 4; 2 is plenty for a small instance
      };

      sidekiq = {
        concurrency = 5; # Default is much higher (often 20); 5–10 cuts background RAM
        memoryKiller = {
          enable = true;     # Gracefully restarts Sidekiq before Linux OOM-kills it
          maxMemory = 1024;  # MiB cap (adjust to fit your total server RAM)
          graceTime = 900;   # Seconds allowed above maxMemory before restart
          shutdownWait = 30; # Seconds to let active jobs finish
        };
      };
    };

    my.web_services."git" = {
      domains = "public";
      root = {
        proxyPass = "http://unix:/run/gitlab/gitlab-workhorse.socket";
      };

      locations."~ ^/.+/((info/refs|git-upload-pack|git-receive-pack|git-upload-archive)$|info/lfs/)" = {
        proxyPass = "http://unix:/run/gitlab/gitlab-workhorse.socket";
        extraConfig = ''
          proxy_read_timeout 300s;
          proxy_send_timeout 300s;
          proxy_buffering off;
        '';
      };

      on_demand = {
        startUnits = [ "gitlab.target" ];
        stopUnits = [ "gitlab.target" "redis-gitlab.service" ];
        idleTimeout = 3600;
        wakeTimeout = 300;
        sshUsers = [ "gitlab" ];
        check = pkgs.writeScriptBin "on-demand-check-git" #fish
          ''
          #!${pkgs.fish}/bin/fish
          ${pkgs.curl}/bin/curl --fail --silent --show-error --max-time 5 \
              --output /dev/null \
              --unix-socket /run/gitlab/gitlab-workhorse.socket \
              http://localhost/-/readiness
          '';
      };
    };

    # GitLab must not start on boot; the on-demand socket starts it on first use.
    systemd.targets.gitlab.wantedBy = lib.mkForce [ ];
    # Redis is dedicated to GitLab, so don't leave it running while GitLab is idle.
    systemd.services.redis-gitlab.wantedBy = lib.mkForce [ ];

    services.openssh.enable = true;

    systemd.tmpfiles.rules = [
      "d ${config.services.gitlab.statePath}/backup 0750 gitlab gitlab - -"
    ];

    users.users.gitlab.extraGroups = [ "on-demand" ];

    systemd.services.gitlab-backup = {
      environment.BACKUP = "dump";
      bindsTo = lib.mkForce [ ];
      preStart = ''
        ${pkgs.curl}/bin/curl --silent --show-error \
        --max-time ${builtins.toString config.my.web_services."git".on_demand.wakeTimeout} \
        --unix-socket /run/on-demand/git.sock \
        http://localhost/-/readiness >/dev/null
        '';
      serviceConfig = {
        ExecCondition = gitlabBackupStale;
        UMask = lib.mkForce "0027";
        Restart = "on-failure";
        RestartSec = "10s";
      };
    };

    my.backups.gitlab = {
      paths = [ "${config.services.gitlab.statePath}/backup" ];
      group = "gitlab";
      exclude = [ "**/*.tmp" ];
      jobAfter = [ "gitlab-backup.service" ];
      jobRequires = [ "gitlab-backup.service" ];
      repos = {
        fritz_behns = {
          externalPath = "/volume1/BackUp/asus_server/gitlab";
          startAt = "*-*-* 05:30";
        };
        proxy = {
          externalPath = "/backup/gitlab";
          startAt = "*-*-* 05:35";
        };
      };
    };
    preservation.preserveAt."/persistent".directories = [
      {
        directory = "/var/gitlab/state";
        user = "gitlab";
        group = "gitlab";
        mode = "0750";
      }
      {
        directory = "/var/lib/redis-gitlab";
        user = "gitlab";
        group = "gitlab";
        mode = "0700";
      }
    ];
  };
}
