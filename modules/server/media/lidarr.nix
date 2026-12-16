{
  flake.modules.nixos.server = { pkgs, pkgs-unstable, ... }: 
    let 
      # Local build from plugins branch
      plugin_branch = pkgs-unstable.lidarr.overrideAttrs (old:
        let
          newDeps = map pkgs-unstable.dotnetCorePackages.fetchNupkg
            (builtins.fromJSON (builtins.readFile ./lidarr-plugins-deps.json));
          oldDeps = old.passthru.nugetDeps;
        in {
        version = "plugins"; # usually harmless to omit

        src = pkgs.fetchFromGitHub {
          owner = "Lidarr";
          repo = "Lidarr";
          rev = "e42a7ca4fd633e021d69da7daa0368b870b0282e";
          hash = "sha256-vjLoMU7Ow9rFFcZjCUvqoKZnrmg3TeB8Cqh1nSF8shM=";
        };

        buildInputs = pkgs-unstable.lib.filter (x: !(builtins.elem x oldDeps)) old.buildInputs
          ++ newDeps;
        passthru = old.passthru // { nugetDeps = newDeps; };
        doCheck = false;

        # .NET SDK 8.0.426+ creates a named Mutex ("NuGet-Migrations") on
        # first run, which fails in Nix builds. Pre-create the migration
        # marker so NuGet skips the mutex entirely.
        preConfigure = ''
          export XDG_DATA_HOME="$TMPDIR/xdg-data"
          mkdir -p "$XDG_DATA_HOME/NuGet/Migrations"
          touch "$XDG_DATA_HOME/NuGet/Migrations/1"
        '';
      });
      # https://github.com/blampe/hearring-aid/blob/main/docs/self-hosted-mirror-setup.md#101-configure-tubifarry-plugin-in-lidarr

    in {

      my.data_groups.media.writers = [ "lidarr" ];

      services.lidarr = { 
        enable = true;
        openFirewall = false;
        #package = pkgs.lidarr;
        package = plugin_branch;
        # package = latest;
      };

      systemd.services.lidarr = {
        /*
        vpnConfinement = {
          enable = true;
          vpnNamespace = "mullvad";
        };
        */

        # For youtube download plugin
        path = [
          pkgs-unstable.ffmpeg
          pkgs-unstable.nodejs
        ];

        # Declaratively download and extract Tubifarry before Lidarr starts
        preStart = let
          tubifarryZip = pkgs.fetchurl {
            url = "https://github.com/TypNull/Tubifarry/releases/download/v2.2.0.4/Tubifarry-v2.2.0.4.net8.0.zip";
            hash = "sha256-FLFdQfIiVoT3PYaEKufM5AyXhgDdOk8UZ/zc1r8BW8o=";
          };
        in ''
          TARGET_DIR="/var/lib/lidarr/.config/Lidarr/plugins/TypNull/Tubifarry"

          # Fast restart check
          if [ ! -f "$TARGET_DIR/Tubifarry.dll" ]; then
            mkdir -p "$TARGET_DIR"
            ${pkgs.unzip}/bin/unzip -o ${tubifarryZip} -d "$TARGET_DIR"
          fi       
        '';
      };

      /*
      services.microsocks = {
        enable = true;
        ip = "0.0.0.0";          
        port = 1080;

        # user = "proxyuser";
        # password = "proxypassword";
      };
      networking.firewall.allowedTCPPorts = [ 1080 ];
      */

      networking.firewall.allowedTCPPorts = [ 8686 ];
      /*
      vpnNamespaces.mullvad = {
        portMappings = [
          { 
            from = 8686;
            to = 8686;
          }
        ];
      };
      */

      my.web_services."lidarr" = {
        domains = "local";
        root = {
          proxyPass = "http://127.0.0.1:8686/"; 
        };
      };
    preservation.preserveAt."/persistent".directories = [
      {
        directory = "/var/lib/lidarr";
        user = "lidarr";
        group = "lidarr";
        mode = "0700";
      }
      {
        directory = "/var/lib/lidarr-youtube-downloader";
        user = "lidarr";
        group = "lidarr";
        mode = "0700";
      }
    ];
    };
}
