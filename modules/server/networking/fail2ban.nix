{
  flake.modules.nixos.server = { pkgs, config, lib, ... }:
    let
      nginxStatusJails = {
        "444" = { maxretry = 2; bantime = "2h";  findtime = "1h"; };
        "418" = { maxretry = 2; bantime = "2h";  findtime = "1h"; };
        #"400" = { maxretry = 3; bantime = "10m";  findtime = "5m";  maxBantime = "30m"; };
        #"401" = { maxretry = 5; bantime = "15m"; findtime = "5m";  maxBantime = "2h";  };
        #"403" = { maxretry = 3; bantime = "10m"; findtime = "2m";  maxBantime = "1h";  };
        #"404" = { maxretry = 10; bantime = "5m";  findtime = "2m";  maxBantime = "10m"; };
        #"405" = { maxretry = 3; bantime = "5m";  findtime = "2m";  maxBantime = "30m"; };
        #"408" = { maxretry = 5; bantime = "5m";  findtime = "2m";  maxBantime = "30m"; };
        #"410" = { maxretry = 5; bantime = "5m";  findtime = "2m";  maxBantime = "30m"; };
        #"422" = { maxretry = 6; bantime = "5m";  findtime = "2m";  maxBantime = "30m"; };
        #"429" = { maxretry = 3; bantime = "10m"; findtime = "2m";  maxBantime = "1h";  };
      };

      phishingStatusCodes = [
        "444"
        "400"
        "401"
        "403"
        "404"
        "410"
        "422"
        "451"
        "5[0-9]{2}"
      ];

      endPath  = "(?=[/?# ])";
      endFile  = "(?=[?# ])";
      endParam = "(?=[=& ])";

      phishingParts = {
        # Hidden files/dirs: /.env, /.git/config, /.aws/credentials
        dotfiles = [
          "/\\.[A-Za-z0-9_-][A-Za-z0-9_.-]*${endPath}"
        ];

        # Backups, dumps, archives, editor temp files
        backupsAndDumps = [
          "\\.(?:bak|backup|old|orig|save|tmp|temp|swp|swo|~)${endFile}"
          "\\.(?:sql|sqlite3?|db|mdb|dump)(?:\\.(?:gz|bz2|xz|zst|zip))?${endFile}"
          "\\.(?:tar(?:\\.(?:gz|bz2|xz|zst))?|tgz|zip|rar|7z)${endFile}"
          "/(?:backups?|dumps?|db_backup)${endPath}"
        ];

        # Keys, certs, credentials, config files
        configsAndKeys = [
          "\\.(?:pem|key|crt|cer|der|p12|pfx|jks|keystore|kdbx?|tfstate)${endFile}"
          "/(?:configs?|configuration|secrets?|credentials?|creds|keys?|certs?)(?:[-_][a-z0-9]+)?\\.(?:ya?ml|toml|xml|ini|conf|cfg|env|properties)${endFile}"
          "/(?:id_(?:rsa|dsa|ecdsa|ed25519)|known_hosts|authorized_keys|shadow|htpasswd|htaccess)${endPath}"
        ];

        # Admin panels, debug/metrics endpoints, API doc probes
        adminAndDebug = [
          "/(?:wp-)?(?:admin|login|signin|sign-in|sso|console|dashboard|manager|portal|cpanel|webmail|phpmyadmin|pma|adminer|plugins)(?:\\.php)?${endPath}"
          "/(?:debug|trace|actuator|metrics|healthz?|readyz?|server-status|phpinfo(?:\\.php)?|info\\.php|elmah\\.axd)${endPath}"
          "/(?:swagger|openapi|graphql|graphiql|api-docs|v[123]/api-docs)${endPath}"
        ];

        # Only params that are rarely legitimate
        suspiciousParams = [
          "[?&](?:debug|xdebug|trace|secrets?|api[_-]?key|password|passwd)${endParam}"
        ];

        scriptProbes = [
          "\\.(?:php[0-9]?|phtml|aspx?|jspx?|cgi)${endPath}"
          # Joomla/other CMS component probes, e.g. ?option=com_acym
          "[?&]option=com_[A-Za-z0-9_]+${endParam}"
        ];
      };

      alwaysOkPaths = [
        "\\.well-known(?:/[^ ]*)?"
        "favicon\\.ico"
        "apple-touch-icon[^ ?#]*\\.png"
        "robots\\.txt"
        "sitemap\\.xml"
        "ads\\.txt"
        "browserconfig\\.xml"
        "site\\.webmanifest"
      ];

      # High-confidence scanner/exploit-tool user agents (matched case-insensitively as substrings)
      scannerUserAgents = [
        "Bot"
        "bot"
        "scan"
        "Scan"
        "ai"
        "Ai"
        "AI"
        "fasthttp"
        "Nx-zDHub"
        "zgrab"
        "masscan"
        "nuclei"
        "nmap"
        "nikto"
        "sqlmap"
        "wpscan"
        "dirbuster"
        "gobuster"
        "feroxbuster"
        "ffuf"
        "wfuzz"
        "acunetix"
        "netsparker"
        "openvas"
        "CensysInspect"
        "l9explore"
        "l9tcpid"
        "LeakIX"
        "Expanse"
        "libwww-perl"
        "httpx - Open-source"
        "Hello, World"
        "Mozilla/5\\.0 zgrab"
        "CensysInspect"
        "CyberConvoyScout"
        "rust_sniffer"
      ];

      statusCodesRegex = codes: "(?:" + lib.concatStringsSep "|" codes + ")";
      phishingStatusAlt = statusCodesRegex phishingStatusCodes;
      phishingPatternAlt = lib.concatStringsSep "|" (lib.flatten (lib.attrValues phishingParts));
      alwaysOkAlt = "(?:" + lib.concatStringsSep "|" alwaysOkPaths + ")";
      scannerUserAgentAlt = lib.concatStringsSep "|" scannerUserAgents;

      credentialPhishingFailRegex =
        ''^\S+ <ADDR> - \S+ \[[^\]]*\] "[A-Z]+ [^" ]*(?:${phishingPatternAlt})[^" ]* HTTP/[\d.]+" ${phishingStatusAlt} \d+'';

      staticWrongPathErrorRegex =
        ''\[error\] \d+#\d+: \*\d+ open\(\) "[^"]*" failed \(\d+: [^)]*\), client: <HOST>, server: [^,]*, request: "[A-Z]+ /[^ "]* HTTP/[\d.]+"'';

      scannerUserAgentFailRegex =
        ''^\S+ <ADDR> - \S+ \[[^\]]*\] "[^"]*" \d+ \d+ "[^"]*" "[^"]*(?:${scannerUserAgentAlt})[^"]*"'';

      accessIgnoreRegex = ''"[A-Z]+ /${alwaysOkAlt}${endFile}'';
      errorIgnoreRegex = ''request: "[A-Z]+ /${alwaysOkAlt}${endFile}'';

      nginxJail = { filter, log, maxretry, extraSettings ? {} }: {
        settings = {
          enabled = true;
          inherit filter maxretry;
          port = "http,https";
          backend = "auto";
          logpath = "${nginxLogDir}/${log}.log";
        } // extraSettings;
      };

      
      nginxStatusFilters = lib.mapAttrs' (status: _: {
        name = "fail2ban/filter.d/nginx-${status}.conf";
        value.text = ''
        [Definition]
        failregex = ^\S+ <ADDR> - \S+ \[.*\] "[A-Z]+ .*" ${status} \d+
        ignoreregex =
        '';
      }) nginxStatusJails;

      nginxStatusJailConfigs = lib.mapAttrs' (status: cfg: {
        name = "nginx-${status}";
        value = nginxJail {
          filter = "nginx-${status}";
          log = "access";
          maxretry = cfg.maxretry;
          extraSettings =
            lib.optionalAttrs (cfg ? bantime) { inherit (cfg) bantime; }
            // lib.optionalAttrs (cfg ? findtime) { inherit (cfg) findtime; }
            // lib.optionalAttrs (cfg ? maxBantime) { "bantime.maxtime" = cfg.maxBantime; };
        };
      }) nginxStatusJails;

      nginxLogDir = "/var/log/nginx";
      sshPorts = lib.concatMapStringsSep "," toString config.services.openssh.ports;
    in {
      services.fail2ban = {
        enable = true;

        maxretry = 5;
        bantime = "1h";
        bantime-increment = {
          enable = true;
          multipliers = "1 2 4 8 16 32 64";
          maxtime = "168h";
          rndtime = "5m";
        };

        daemonSettings.Definition.dbpurgeage = "30d";

        ignoreIP = [
          "127.0.0.1/8"
          "::1"
          "10.0.0.0/24"
          "fd00:10::/64"
          "10.1.0.0/24"
          "fd00:11::/64"
          "10.2.0.0/24"
          "fd00:12::/64"
        ];

        jails = {
          DEFAULT.settings.findtime = "1h";

          sshd.settings = {
            enabled = true;
            port = sshPorts;
            filter = "sshd";
            backend = "systemd";
            journalmatch = ''_SYSTEMD_UNIT=sshd.service'';
            maxretry = 2;
            findtime = "1d";
            bantime = "6h";
          };

          nginx-static-wrong-path = nginxJail {
            filter = "nginx-static-wrong-path";
            log = "error";
            maxretry = 2;
            extraSettings = {
              findtime = "5m";
              bantime = "15m";
            };
          };

          nginx-phishing = nginxJail {
            filter = "nginx-phishing";
            log = "access";
            maxretry = 2;
            extraSettings = {
              findtime = "1h";
              bantime = "1h";
            };
          };

          nginx-scanner = nginxJail {
            filter = "nginx-scanner-ua";
            log = "access";
            maxretry = 1;
            extraSettings = {
              findtime = "10m";
              bantime = "6h";
            };
          };

          maddy.settings = {
            enabled = true;
            port = "25,465,587,143,993";
            filter = "maddy";
            backend = "systemd";
            journalmatch = "_SYSTEMD_UNIT=maddy.service";
            maxretry = 3;
            findtime = "1d";
            bantime = "5h";
          };
        } // nginxStatusJailConfigs;
      };

      environment.etc = {
        "fail2ban/filter.d/nginx-static-wrong-path.conf".text = ''
          [Definition]
          failregex = ${staticWrongPathErrorRegex}
          ignoreregex = ${accessIgnoreRegex}
          datepattern = {^LN-BEG}
        '';

        "fail2ban/filter.d/nginx-phishing.conf".text = ''
          [Definition]
          failregex = ${credentialPhishingFailRegex}
          ignoreregex = ${errorIgnoreRegex} 
        '';

        "fail2ban/filter.d/maddy.conf".text = ''
          [Definition]
          failregex = submission/sasl: authentication failed.*"src_ip":"\[?<HOST>\]?(?::\d+)?"
                      smtp: RCPT error.*"src_ip":"\[?<HOST>\]?(?::\d+)?"
                      (?:smtp|submission|imap): error handling \[?<HOST>\]?:\d+:
          ignoreregex =
        '';

        "fail2ban/filter.d/nginx-scanner-ua.conf".text = ''
          [Definition]
          failregex = ${scannerUserAgentFailRegex}
          ignoreregex =
        '';
      } // nginxStatusFilters;
    preservation.preserveAt."/persistent".directories = [
      {
        directory = "/var/lib/fail2ban";
        user = "root";
        group = "root";
        mode = "0750";
      }
    ];
    };
}
