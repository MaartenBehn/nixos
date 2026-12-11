{
  flake.modules.nixos.server = { pkgs, ... }: {
    environment.systemPackages = [ pkgs.goaccess ];

    systemd.services.goaccess = {
      description = "GoAccess Real-time Web Log Analyzer";
      after = [ "network.target" "nginx.service" ];
      wantedBy = [ "multi-user.target" ];

      serviceConfig = {
        Type = "simple";
        ExecStart = pkgs.writeShellScript "run-goaccess" ''
          ${pkgs.goaccess}/bin/goaccess /var/log/nginx/access.log \
          -o /var/lib/goaccess/index.html \
          --log-format='%v:%^ %h %^[%d:%t %^] "%r" %s %b "%R" "%u"' \
          --date-format='%d/%b/%Y' \
          --time-format='%H:%M:%S' \
          --real-time-html \
          --ws-url=wss://stats.local.stroby.org:443/goaccess-ws \
          --port=7890
          '';        
        Restart = "always";
        RestartSec = "5s";
        StateDirectory = "goaccess";
        User = "root"; # Needed to access Nginx access logs
      };
    };

    
    my.web_services.stats = {
      domains = "local";

      root = {
        alias = "/var/lib/goaccess/";
        index = "index.html";
      };

      locations = {
        "/goaccess-ws" = {
          proxyPass = "http://127.0.0.1:7890";
          extraConfig = ''
            proxy_http_version 1.1;
            proxy_set_header Upgrade $http_upgrade;
            proxy_set_header Connection "upgrade";
            proxy_set_header Host $host;
            proxy_set_header X-Real-IP $remote_addr;
            proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
            proxy_read_timeout 86400s;
            proxy_send_timeout 86400s;          
          '';
        };
      };
    };
    preservation.preserveAt."/persistent".directories = [
      {
        directory = "/var/lib/goaccess";
        user = "root";
        group = "root";
        mode = "0755";
      }
    ];
  };
}
