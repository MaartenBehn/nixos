{
  flake.modules.nixos.server = {
    services.ntfy-sh = {
      enable = true;
      settings = {
        base-url = "https://ntfy.stroby.org";
        listen-http = "127.0.0.1:8090";
      };
    };

    my.web_services."ntfy" = {
      domains = "all";
      root = {
        proxyPass = "http://127.0.0.1:8090/"; 
        proxyWebsockets = true; 
      };
    }; 
    preservation.preserveAt."/persistent".directories = [
      "/var/lib/private/ntfy-sh"
    ];
  };
}
