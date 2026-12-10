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

      my.permissions.dataGroups.media.writers = [ "slskd" ];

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
    };
}
