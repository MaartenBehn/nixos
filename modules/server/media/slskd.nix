{
  flake.modules.nixos.server = { pkgs, lib, ... }: 
    let 
      env_file = pkgs.writeTextFile {
        name = "slskd_env";
        text = ''
SLSKD_USERNAME=Stroby241
SLSKD_PASSWORD=SoulSeek+240803
        '';
      };
    in {

      my.data_groups.media.writers = [ "slskd" ];

      services.slskd = { 
        enable = true;
        openFirewall = false;
        domain = "slskd.local";
        environmentFile = env_file;
        settings = {
          directories = {
            incomplete = "/media/downloads/temp/soulseek";
            downloads = "/media/downloads/soulseek";
            uploads = "/media/upload/soulseek";
          };
          shares = {
            directories = [
              "[movies_0]/media/videos/movies"
              "[shows_0]/media/videos/shows"
              "[movies_1]/media/videos_data/movies"
              "[shows_1]/media/videos_data/shows"
              "[music_0]/media/music"
              "[audiobooks_0]/media/audiobooks"
              "[books_0]/media/books"
            ]; 
          };

          global = {
            upload = {
              slots = 20;
            };
            download = {
              slots = 500;
              speed_limit = 1000;
            };
          };


          soulseek = {
            username = "Stroby241";
            password = "SoulSeek+240803";
          };

          web = {
            #host = "127.0.0.1";
            #port = 5030;
            authentication = {
              disabled = false;
              apiKeys = {
                lidarr = {
                  key = "nuewbginjie5623vh";
                };
                homepage = {
                  key = "KdAv1xDuHxH5YNDHLHtvx1OqXpovPAOnaksRoR/EZ6MDM8CVNY0P2f9Qp9LZCJkg";
                };
              };
            };
          };
        };
      };

      systemd.services.slskd = {
        vpnConfinement = {
          enable = true;
          vpnNamespace = "mullvad";
        };
      };

      # vpnConfinement bind-mounts the configured directories, so they must
      # exist before the service starts (otherwise it fails with 226/NAMESPACE).
      systemd.tmpfiles.rules = [
        "d /media/downloads/temp/soulseek 2770 slskd media -"
        "d /media/downloads/soulseek 2770 slskd media -"
        "d /media/upload/soulseek 2770 slskd media -"
      ];

      vpnNamespaces.mullvad = {
        portMappings = [
          { 
            from = 5030;
            to = 5030;
          }
        ];
      };

      my.web_services."slskd" = {
        domains = "local";
        root = {
          proxyPass = lib.mkForce "http://192.168.15.1:5030/"; 
        };
      };
    preservation.preserveAt."/persistent".directories = [
      {
        directory = "/var/lib/slskd";
        user = "slskd";
        group = "slskd";
        mode = "0700";
      }
    ];
    };
}
