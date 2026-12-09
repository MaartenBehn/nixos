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
    default_borg_settings = import ../system/_borg_settings.nix { inherit config; };
    borg_settings = default_borg_settings // {
      group = "gitlab";
      paths = [
        "${config.services.gitlab.statePath}/backup"
      ];
      exclude = [
        "**/*.tmp"
      ];
    };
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

    systemd.timers.gitlab-backup = {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = "*-*-* 05:20:00";
        Persistent = true;
      };
    };

    systemd.services.gitlab-backup = {
      environment.BACKUP = "dump";
      # The backup needs a running GitLab, but must not leave it running when it
      # was only started for the backup.
      bindsTo = lib.mkForce [ ];
      preStart = "${pkgs.fish}/bin/fish -c '${config.systemd.package}/bin/systemctl start gitlab.target'";
      postStop = "${pkgs.fish}/bin/fish -c 'if not ${config.systemd.package}/bin/systemctl is-active --quiet on-demand-git.service; ${config.systemd.package}/bin/systemctl stop gitlab.target redis-gitlab.service; end'";
      serviceConfig = {
        UMask = lib.mkForce "0027";
      };
      postStart = ''
        ${pkgs.coreutils}/bin/chmod 0750 ${config.services.gitlab.statePath}/backup || true
        ${pkgs.coreutils}/bin/chmod 0640 ${config.services.gitlab.statePath}/backup/dump_gitlab_backup.tar || true
      '';
    };

    services.borgbackup.jobs.fritz_behns_gitlab = borg_settings // {
      repo = "ssh://Stroby@192.168.178.39/volume1/BackUp/asus_server/gitlab";
      startAt = "*-*-* 05:30";
    };

    services.borgbackup.jobs.proxy_gitlab = borg_settings // {
      repo = "ssh://root@10.0.0.1/backup/gitlab";
      startAt = "*-*-* 05:35";
    };

    systemd.services.borgbackup-job-fritz_behns_gitlab = {
      vpnConfinement = {
        enable = true;
        vpnNamespace = "fritz";
      };
      onFailure = [ "unit-status@%n.service" ];
      requires = [ "fritz_behns_vpn_check.service" "gitlab-backup.service" ];
      after = [ "fritz_behns_vpn_check.service" "gitlab-backup.service" ];
    };

    systemd.services.borgbackup-job-proxy_gitlab = {
      onFailure = [ "unit-status@%n.service" ];
      requires = [ "gitlab-backup.service" ];
      after = [ "gitlab-backup.service" ];
    };
  };
}
