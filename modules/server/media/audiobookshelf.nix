{
  flake.modules.nixos.server = { config, ... }: {

    services.audiobookshelf = {
      enable = true;
      port = 8082;
    };
    
    my.data_groups.media.members = [ config.services.audiobookshelf.user ];

    my.web_services."audiobookshelf" = {
      domains = "all";
      root = {
        proxyPass = "http://127.0.0.1:${builtins.toString config.services.audiobookshelf.port}/";
        proxyWebsockets = true;
      };
    };
    preservation.preserveAt."/persistent".directories = [
      {
        directory = "/var/lib/audiobookshelf";
        user = "audiobookshelf";
        group = "audiobookshelf";
        mode = "0700";
      }
    ];
  };
}
