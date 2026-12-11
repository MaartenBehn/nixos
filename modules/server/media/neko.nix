{
  /*
  flake-file.inputs = {
    neko = {
      url = "github:MaartenBehn/neko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };
  */

  flake.modules.nixos.server = { config, lib, pkgs, ... }: {
    services.coturn = {
      enable = true;
      realm = "neko.local.stroby.org";
      listening-port = 3478;
      min-port = 49152;
      max-port = 49252;
      no-cli = true;
      no-tls = true;
      no-dtls = true;
      extraConfig = ''
        user=nekouser:nekopass
        listening-ip=192.168.15.5
        listening-ip=${config.my.local_ip}
        listening-ip=10.1.0.2
        listening-ip=10.2.0.1
      '';
    };

    networking.firewall.allowedTCPPorts = [ 3478 ];
    networking.firewall.allowedUDPPorts = [ 3478 ];
    networking.firewall.allowedUDPPortRanges = [
      { from = 49152; to = 49252; }
    ];

    virtualisation.oci-containers.containers.neko = {
      image = "m1k1o/neko:firefox";
      autoStart = true;
      environment = {
        NEKO_DESKTOP_SCREEN = "1920x1080@30";
        NEKO_MEMBER_PROVIDER = "noauth";
        NEKO_WEBRTC_EPR = "52000-52100";
        NEKO_WEBRTC_ICELITE = "0";
        NEKO_SERVER_BIND = "192.168.15.1:8044";
        NEKO_SERVER_PROXY = "true";
        NEKO_WEBRTC_ICESERVERS_FRONTEND = builtins.toJSON [
          { urls = [ "turn:${config.my.local_ip}:3478" ]; username = "nekouser"; credential = "nekopass"; }
          { urls = [ "turn:10.1.0.2:3478" ]; username = "nekouser"; credential = "nekopass"; }
          { urls = [ "turn:10.2.0.1:3478" ]; username = "nekouser"; credential = "nekopass"; }
        ];
        NEKO_WEBRTC_ICESERVERS_BACKEND = builtins.toJSON [
          { urls = [ "turn:192.168.15.5:3478" ]; username = "nekouser"; credential = "nekopass"; }
        ];     
        NEKO_FILETRANSFER_ENABLED = "true";
        NEKO_FILETRANSFER_DIR = "/home/neko/Downloads";
        NEKO_FILETRANSFER_REFRESH_INTERVAL = "30s";
        NEKO_FILETRANSFER_USER_DOWNLOAD = "true";
        NEKO_FILETRANSFER_USER_UPLOAD = "true";
        NEKO_FILETRANSFER_USER_DELETE = "true";
      };
      extraOptions = [
        "--shm-size=2g"
        "--cap-add=SYS_ADMIN"
        "--network=host"
      ];
    };

    systemd.services.podman-neko.vpnConfinement = {
      enable = true;
      vpnNamespace = "mullvad";
    };

    # podman's rootful image/container storage (oci-containers uses podman)
    preservation.preserveAt."/persistent".directories = [
      {
        directory = "/var/lib/containers";
        user = "root";
        group = "root";
        mode = "0700";
      }
    ];

    vpnNamespaces.mullvad = {
      allowedEgress = [ "192.168.15.5" ];

      portMappings = [
        { from = 8044; to = 8044; }
        { from = 3478; to = 3478; }
      ] ++ (lib.range 52000 52100 |> map (p: { from = p; to = p; protocol = "udp"; }));
    };

    systemd.services.podman-neko.wantedBy = lib.mkForce [ ];
    systemd.services.podman-neko.after = [ "coturn.service" ];
    systemd.services.coturn.wantedBy = lib.mkForce [ ];

    my.web_services."neko" = {
      domains = "local";
      root = {
        proxyPass = "http://192.168.15.1:8044/";
      };

      locations."/ws" = {
        proxyPass = "http://192.168.15.1:8044/";
        proxyWebsockets = true;
        extraConfig = ''
          proxy_read_timeout 3600s;
          proxy_send_timeout 3600s;
          proxy_buffering off;
        '';
      };

      on_demand = {
        startUnits = [ "podman-neko.service" "coturn.service" ];
        stopUnits = [ "podman-neko.service" "coturn.service" ];
        #idleTimeout = 3600;
        idleTimeout = 60;
        wakeTimeout = 300;

        check = pkgs.writeScriptBin "on-demand-check-neko" #fish
          ''
          #!${pkgs.fish}/bin/fish
          set curl ${pkgs.curl}/bin/curl
          set stun ${pkgs.coturn}/bin/turnutils_stunclient

          # Neko web UI/API is serving.
          $curl --fail --silent --show-error --max-time 5 \
              --output /dev/null \
              http://192.168.15.1:8044/health
          or exit 1

          # TURN is bound and answering STUN requests on the advertised address.
          $stun -p 3478 -t 3000 ${config.my.local_ip} >/dev/null 2>&1
          or exit 1

          exit 0
          '';
      };
    };

    /*
    virtualisation.oci-containers.containers.neko-public = {
      image = "m1k1o/neko:firefox";
      autoStart = true;
      environment = {
        NEKO_DESKTOP_SCREEN = "1920x1080@30";
        NEKO_MEMBER_PROVIDER = "multiuser";
        NEKO_MEMBER_MULTIUSER_ADMIN_PASSWORD="admin";
        NEKO_MEMBER_MULTIUSER_USER_PASSWORD="neko";
        NEKO_WEBRTC_EPR = "52100-52200";
        NEKO_WEBRTC_ICELITE = "0";
        NEKO_SERVER_BIND = "127.0.0.1:8045";
        NEKO_SERVER_PROXY = "true";
        NEKO_WEBRTC_ICESERVERS_FRONTEND = builtins.toJSON [
          { urls = [ "turn:${config.local_ip}:3478" ]; username = "nekouser"; credential = "nekopass"; }
          { urls = [ "turn:10.1.0.2:3478" ]; username = "nekouser"; credential = "nekopass"; }
          { urls = [ "turn:10.2.0.1:3478" ]; username = "nekouser"; credential = "nekopass"; }
        ];
        NEKO_WEBRTC_ICESERVERS_BACKEND = builtins.toJSON [
          { urls = [ "turn:${config.local_ip}:3478" ]; username = "nekouser"; credential = "nekopass"; }
        ];      
      };
      extraOptions = [
        "--shm-size=2g"
        "--cap-add=SYS_ADMIN"
        "--network=host"
      ];
    };

    my.web_services."neko-public" = {
      domains = "local";
      root = {
        proxyPass = "http://127.0.0.1:8045/";
        proxyWebsockets = true;
      };
    };
    */
  };
}
