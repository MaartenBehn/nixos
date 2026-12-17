{
  flake.modules.nixos.server = { config, lib, ... }: {

    # Media Folders: 
    # /media
    # /mnt/Data/media
    # 
    # Permissions: 2770 
    # 2 -> create all files with group of folder 
    # 770 -> only owner and group can acces it
    # set default facl for permissions
    #
    # sudo chgrp -R media /media
    # sudo chgrp -R media /mnt/Data/media
    # sudo chmod -R 2770 /media
    # sudo chmod -R 2770 /mnt/Data/media
    # sudo setfacl -R -d -m g::rwx /media
    # sudo setfacl -R -d -m g::rwx /mnt/Data/media
    # sudo setfacl -R -d -m o::--- /media
    # sudo setfacl -R -d -m o::--- /mnt/Data/media
    # 
    # show groups: getent group
    # show facl: getfacl 

    my.data_groups.media.writers = [ "jellyfin" ];
    
    services.jellyfin.enable = true;

    # Client Discovery (7359/UDP): Allows clients to discover Jellyfin on the local network. A broadcast message to this port will return detailed information about your server that includes name, ip-address and ID.
    networking.firewall.allowedUDPPorts = [ 7359 ];

    my.web_services."media" = {
      domains = "all";
      root = {
        proxyPass = "http://127.0.0.1:8096/";
        proxyWebsockets = true;
        extraConfig = ''
          # Large movie downloads can stall for long periods on an unstable
          # uplink. NixOS's recommended proxy settings default these to 60s,
          # which aborts resumable downloads mid-transfer. Raise them to 1h.
          proxy_connect_timeout 30s;
          proxy_read_timeout 3600s;
          proxy_send_timeout 3600s;
          send_timeout 3600s;

          # Do not buffer/download responses to /var/cache/nginx (which lives
          # on the 4G tmpfs root here). Streaming directly lets clients seek
          # and resume via HTTP Range without filling tmpfs.
          proxy_buffering off;
        '';
      };
    };

    # Backups
    my.backups.shibari_study = {
      paths = [ "/media/videos_data/shibari_study" ];
      group = "media";
      repos.fritz_behns = {
        externalPath = "/volume1/BackUp/asus_server/study";
        startAt = "*-*-* 01:30";
      };
    };

    preservation.preserveAt."/persistent".directories = [
      {
        directory = "/var/lib/jellyfin";
        user = "jellyfin";
        group = "jellyfin";
        mode = "0700";
      }
      {
        directory = "/var/cache/jellyfin";
        user = "jellyfin";
        group = "jellyfin";
        mode = "0700";
      }
    ];
  };
}
