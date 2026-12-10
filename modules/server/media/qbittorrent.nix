{
  flake.modules.nixos.server = { pkgs, config , ... }: { 

    my.permissions.dataGroups.media.writers = [ "qbittorrent-nox" ];

    vpnNamespaces.mullvad = {
      portMappings = [
        { 
          from = 8083;
          to = 8083;
        }
      ];
      openVPNPorts = [{
        port = 11429;
        protocol = "both";
      }
        {
          port = 64215;
          protocol = "both";
        }];
    };


    systemd.services.qbittorrent-nox = {
      vpnConfinement = {
        enable = true;
        vpnNamespace = "mullvad";
      };

      path = with pkgs; [
        qbittorrent-nox
        curl
      ];

      script = "
      curl ipinfo.io;
      qbittorrent-nox --confirm-legal-notice;
      ";

      wantedBy = [ "multi-user.target" ];
      serviceConfig.User = config.my.username;
    };

    my.web_services."qbittorrent" = {
      domains = "local";
      root = {
        proxyPass = "http://192.168.15.1:8083/"; 
      };
    };
  };

  flake.modules.homeManager.server = { config, ... }: {
    home.file = {  
      "/home/${config.my.username}/.config/qBittorrent/qBittorrent.conf" = { 
        force = true;
        text = ''
          [Application]
          FileLogger\Age=1
          FileLogger\AgeType=1
          FileLogger\Backup=true
          FileLogger\DeleteOld=true
          FileLogger\Enabled=true
          FileLogger\MaxSizeBytes=66560
          FileLogger\Path=/.local/share/qBittorrent/logs

          [BitTorrent]
          Session\AlternativeGlobalDLSpeedLimit=1000
          Session\AlternativeGlobalUPSpeedLimit=1000
          Session\DefaultSavePath=/media/downloads
          Session\ExcludedFileNames=
          Session\GlobalDLSpeedLimit=20000
          Session\GlobalUPSpeedLimit=1000
          Session\Interface=mullvad0
          Session\InterfaceName=mullvad0
          Session\Port=11429
          Session\QueueingSystemEnabled=false
          Session\SSL\Port=64215
          Session\TempPath=/media/downloads/temp
          Session\TempPathEnabled=true
          Session\UseAlternativeGlobalSpeedLimit=true
          Session\UseCategoryPathsInManualMode=true

          [Core]
          AutoDeleteAddedTorrentFile=Never

          [LegalNotice]
          Accepted=true

          [Meta]
          MigrationVersion=8

          [Preferences]
          General\Locale=en
          MailNotification\password=qbittorrent+240803
          MailNotification\req_auth=true
          MailNotification\username=stroby
          Scheduler\end_time=@Variant(\0\0\0\xf\0\x36\xee\x80)
          Scheduler\start_time=@Variant(\0\0\0\xf\x4\x13\xb3\x80)
          WebUI\AuthSubnetWhitelist=@Invalid()
          WebUI\LocalHostAuth=false
          WebUI\MaxAuthenticationFailCount=0
          WebUI\Password_PBKDF2="@ByteArray(hbfqcjsSYVJ4wZ44izyo7g==:vCnpTGzM6mhKoIEEiV8ybaPvFTX++AdR1ANs9dEKIcaoz4E7akMy33r1g24e/i2C3+c1IuV3sR+Pb1L5XspxDQ==)"
          WebUI\Port=8083
          WebUI\ReverseProxySupportEnabled=true
          WebUI\SessionTimeout=0
          WebUI\TrustedReverseProxiesList=qbittorrent.local.stroby.org
          WebUI\Username=stroby

          [RSS]
          AutoDownloader\DownloadRepacks=true
          AutoDownloader\SmartEpisodeFilter=s(\\d+)e(\\d+), (\\d+)x(\\d+), "(\\d{4}[.\\-]\\d{1,2}[.\\-]\\d{1,2})", "(\\d{1,2}[.\\-]\\d{1,2}[.\\-]\\d{4})"

          [SearchEngines]
          disabledEngines=torrentproject        
        ''; 
        executable = false; 
      };
    }; 
  };
}
