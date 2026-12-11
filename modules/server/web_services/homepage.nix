{ lib, ... }: let
  secrets = {
    "jellyfin_homepage_key" = { bitwarden = { name = "Jellyfin"; field = "homepage_key"; }; };
    "seer_key" = { bitwarden = { name = "Seerr"; field = "key"; }; };
    "qbittorrent_username" = { bitwarden = { name = "qbittorrent"; field = "username"; }; };
    "qbittorrent_password" = { bitwarden = { name = "qbittorrent"; field = "password";}; };
    "slskd_key" = { bitwarden = { name = "slskd"; field = "key"; }; };

    "prowlarr_key" = { bitwarden = { name = "prowlarr"; field = "key"; }; };
    "sonarr_key" = { bitwarden = { name = "sonarr"; field = "key"; }; };
    "radarr_key" = { bitwarden = { name = "radarr"; field = "key"; }; };
    "lidarr_key" = { bitwarden = { name = "lidarr"; field = "key"; }; };
    "whisparr_key" = { bitwarden = { name = "whisparr"; field = "key"; }; };

    "immich_key" = { bitwarden = { name = "Immich"; field = "key"; }; };
    "gitlab_key" = { bitwarden = { name = "Gitlab Stroby"; field = "homepage_key"; }; };

    "home_assistant_key" = { bitwarden = { name = "Home Assistant"; field = "key"; }; }; 
    "sparkyfitness_key" = { bitwarden = { name = "sparkyfitness"; field = "key"; }; };
    
    "navidrome_homepage_key" = { bitwarden = { name = "Navidrome"; field = "homepage_key"; }; };
    "navidrome_homepage_salt" = { bitwarden = { name = "Navidrome"; field = "homepage_salt"; }; };
  };

  to_var = (s: "HOMEPAGE_FILE_${lib.toUpper s}");
in {

  my.secrets.server = lib.mapAttrs (name: value: value // {
    owner = "homepage-dashboard";
  }) secrets;

  flake.modules.nixos.server = { config, lib, inputs,  pkgs-unstable, ... }: 
    {
      systemd.services.homepage-dashboard.environment = lib.mapAttrs' (name: value: {
        name = (to_var name);
        value = config.my.secrets.${name}.path;
      }) secrets;
      
      users.users.homepage-dashboard = {
        isSystemUser = true;
        group = "nginx";
      };

      systemd.services.homepage-dashboard = {
        serviceConfig.User = "homepage-dashboard";
      };

      services.homepage-dashboard = {
        # https://gethomepage.dev/

        enable = true;
        package = pkgs-unstable.homepage-dashboard;
        listenPort = 8085;
        allowedHosts = "main.${config.my.domains.local},127.0.0.1:8085";

        settings = {
          title = "Stroby's Home Server";
          background = {
            image = "https://main.${config.my.domains.local}/wallpapers/forest_road.jpg";
            #blur = "sm";
          };
          cardBlur = "xs";
          theme = "dark";
          color = "slate";
        };

        bookmarks = [];

        services = [
          {
            Media = [
              {
                Jellyfin = {
                  href = "https://media.${config.my.domains.public}/";
                  description = "Media Server";

                  icon = "https://main.${config.my.domains.local}/icons/jellyfin.svg";
                  widget = {
                    type = "jellyfin";
                    url = "https://media.${config.my.domains.public}/";
                    key = "{{${to_var "jellyfin_homepage_key"}}}";
                    version = 2;
                    enableBlocks = true;
                    enableNowPlaying = true;
                    enableUser = true;
                    enableMediaControl = true;
                    showEpisodeNumber = true;
                    expandOneStreamToTwoRows = true;
                  };
                };
              }
              {
                Navidrome = {
                  href = "https://navidrome.${config.my.domains.public}/";
                  description = "Music Media Server";
                  icon = "https://main.${config.my.domains.local}/icons/navidrome.svg";
                  widget = {
                    type = "navidrome";
                    url = "https://navidrome.${config.my.domains.public}/";
                    user = "stroby";
                    
                    /*
                      generating with fish
                      set password "<Password>"
                      set s (openssl rand -hex 6)
                      set t (printf "%s%s" "$password" "$s" | md5sum | string match -r '[0-9a-f]{32}' | string lower)
                      echo "s=$s&t=$t"
                    */
                    token = "{{${to_var "navidrome_homepage_key"}}}";
                    salt = "{{${to_var "navidrome_homepage_salt"}}}";
                  };
                };
              }
              {
                Jellyseerr = {
                  href = "https://seerr.${config.my.domains.local}/";
                  description = "Media Requester";
                  icon = "https://main.${config.my.domains.local}/icons/jellyseerr.png";
                  widget = {
                    type = "jellyseerr";
                    url = "https://seerr.${config.my.domains.local}/";
                    key = "{{${to_var "seer_key"}}}";
                  };
                };
              }
              {
                Qbittorrent = {
                  href = "https://qbittorrent.${config.my.domains.local}/";
                  description = "Torrent Downloader";
                  icon = "https://main.${config.my.domains.local}/icons/qbittorrent.svg";
                  widget = {
                    type = "qbittorrent";
                    url = "https://qbittorrent.${config.my.domains.local}/";
                    username = "{{${to_var "qbittorrent_username"}}}";
                    password = "{{${to_var "qbittorrent_password"}}}";
                    enableLeechProgress = true;
                  };
                };
              }
              {
                Slskd = {
                  href = "https://slskd.${config.my.domains.local}/";
                  description = "Usenet Downloader";
                  icon = "https://main.${config.my.domains.local}/icons/slskd.ico";
                  widget = {
                    type = "slskd";
                    url = "https://slskd.${config.my.domains.local}/";
                    key = "{{${to_var "slskd_key"}}}";
                  };
                };
              }
              {
                Prowlarr = {
                  href = "https://prowlarr.${config.my.domains.local}/";
                  description = "Indexer Manager";
                  icon = "https://main.${config.my.domains.local}/icons/prowlarr.svg";
                  widget = {
                    type = "prowlarr";
                    url = "https://prowlarr.${config.my.domains.local}/";
                    key = "{{${to_var "prowlarr_key"}}}";
                  };
                };
              }
              {
                Sonarr = {
                  href = "https://sonarr.${config.my.domains.local}/";
                  description = "Show Search Engine";
                  icon = "https://main.${config.my.domains.local}/icons/sonarr.svg";
                  widget = {
                    type = "sonarr";
                    url = "https://sonarr.${config.my.domains.local}/";
                    key = "{{${to_var "sonarr_key"}}}";
                  };
                };
              }
              {
                Radarr = {
                  href = "https://radarr.${config.my.domains.local}/";
                  description = "Movie Search Engine";
                  icon = "https://main.${config.my.domains.local}/icons/radarr.svg";
                  widget = {
                    type = "radarr";
                    url = "https://radarr.${config.my.domains.local}/";
                    key = "{{${to_var "radarr_key"}}}";
                    enableQueue = true;
                  };
                };
              }
              {
                Lidarr = {
                  href = "https://lidarr.${config.my.domains.local}/";
                  description = "Music Search Engine";
                  icon = "https://main.${config.my.domains.local}/icons/lidarr.svg";
                  widget = {
                    type = "lidarr";
                    url = "https://lidarr.${config.my.domains.local}/";
                    key = "{{${to_var "lidarr_key"}}}";
                  };
                };
              }
              {
                Whisparr = {
                  href = "https://whisparr.${config.my.domains.local}/";
                  description = "Adult Search Engine";
                  icon = "https://main.${config.my.domains.local}/icons/whisparr.svg";
                };
              }
              {
                AudioMuse = {
                  href = "https://audiomuse.${config.my.domains.local}/";
                  description = "Music Embedding Engine";
                  icon = "https://main.${config.my.domains.local}/icons/audiomuse.png";
                };
              }
            ];
          }
          {
            Home = [
              {
                Vaultwarden = {
                  href = "https://vaultwarden.${config.my.domains.public}";
                  description = "Password Manager";
                  icon = "https://main.${config.my.domains.local}/icons/vaultwarden.svg";
                };
              }
              {
                Baikal = {
                  href = "https://baikal.${config.my.domains.public}";
                  description = "Caldav Server";
                  icon = "https://main.${config.my.domains.local}/icons/baikal.svg";
                };
              }
              {
                Gitlab = {
                  href = "https://git.${config.my.domains.public}/";
                  description = "Git Remote";
                  icon = "https://main.${config.my.domains.local}/icons/gitlab.svg";
                  widget = {
                    type = "gitlab";
                    url = "https://git.${config.my.domains.public}/";
                    user_id = "3";
                    key = "{{${to_var "gitlab_key"}}}";
                  };
                };
              }
              {
                Immich = {
                  href = "https://immich.${config.my.domains.public}/";
                  description = "Fotos";
                  icon = "https://main.${config.my.domains.local}/icons/immich.ico";
                  widget = {
                    type = "immich";
                    url = "https://immich.${config.my.domains.public}/";
                    key = "{{${to_var "immich_key"}}}";
                    version = 2;
                  };
                };
              }
              {
                "Actual Budget" = {
                  href = "https://budget.${config.my.domains.public}";
                  description = "Budgeting App";
                  icon = "https://main.${config.my.domains.local}/icons/actualbudget.svg";
                };
              }
              {
                Fitness = {
                  href = "https://fitness.${config.my.domains.public}/";
                  description = "Fitness and Nutrition Tracker";
                  icon = "https://main.${config.my.domains.local}/icons/sparkyfitness.webp";
                  widget = {
                    type = "sparkyfitness";
                    url = "https://fitness.${config.my.domains.public}/";
                    key = "{{${to_var "sparkyfitness_key"}}}";
                  };
                }; 
              }
              {
                HomeAssistant = {
                  href = "https://home.${config.my.domains.local}/";
                  description = "Smart Home";
                  icon = "https://main.${config.my.domains.local}/icons/homeassistant.svg";
                  widget = {
                    type = "homeassistant";
                    url = "https://home.${config.my.domains.local}/";
                    key = "{{${to_var "home_assistant_key"}}}";
                    custom = [
                      {
                        state = "sensor.plug_asus_energy_total";
                        label = "Server usage total";
                      }
                      {
                        state = "sensor.plug_asus_energy_today";
                        label = "Server usage today";
                      }
                    ];
                  };
                };
              }
              {
                ntfy = {
                  href = "https://ntfy.${config.my.domains.public}";
                  description = "Notification Server";
                  icon = "https://main.${config.my.domains.local}/icons/ntfy.svg";
                };
              }
            ];
          }
          {
            Data = [
              {
                Notes = {
                  href = "https://notes.${config.my.domains.public}";
                  description = "Uni Notes";
                  icon = "https://main.${config.my.domains.local}/icons/obsidian.svg";
                };
              }
              {
                FileBrowser = {
                  href = "https://files.stroby.org";
                  description = "Server Files";
                  icon = "https://main.${config.my.domains.local}/icons/filebrowser.png";
                };
              }
              {
                Syncthing = {
                  href = "https://syncthing.${config.my.domains.local}/";
                  description = "Notes syncing";
                  icon = "https://main.${config.my.domains.local}/icons/syncthing.svg";
                };
              }
              {
                NextCloud = {
                  href = "https://cloud.stroby.org/";
                  description = "Cloude Storage";
                  icon = "https://main.${config.my.domains.local}/icons/nextcloud.svg";
                };
              }
            ];
          }
        ];

        widgets = [
          {
            datetime = {
              text_size = "xl";
              format = {
                timeStyle = "short";
                hourCycle = "h23";
              };
            };
          }
          {
            resources = {
              cpu = true;
              cputemp = true;
              units = "metric";
              memory = true;
              #network = true;
              #disk = "/";
            };
          }
        ];

        kubernetes = { };

        docker = { };

        customJS = "";
        customCSS = "";
      };

      my.web_services."main" = {
        domains = "local";
        root = {
          proxyPass = "http://127.0.0.1:8085/"; 
        };

        locations = {
          "/icons/" = {
            alias = "${../../../assets/icons}/";
            extraConfig = ''
            allow all;
            expires 30d;
            '';
          };
          "/wallpapers/"  = {
            alias = "${../../../assets/wallpapers}/";
            extraConfig = ''
            allow all;
            expires 30d;
            '';
          };
        };
      };
    # homepage-dashboard runs with DynamicUser, so its StateDirectory lives
    # under /var/lib/private with a systemd-managed owner.
    preservation.preserveAt."/persistent".directories = [
      "/var/lib/private/homepage-dashboard"
    ];
    };
}
