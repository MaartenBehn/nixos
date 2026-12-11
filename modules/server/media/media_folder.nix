{
  flake.modules.nixos.server = { config, ... }: {
    my.data_groups.media = {
      enable = true;
      path = "/media";
      owner = config.my.username;
      group = "media";
      dirMode = "2770";
      acl = "rwx";
      umask = "0007";
      recursive = true;
    };

    preservation.preserveAt."/persistent".directories = [
      {
        directory = "/media";
        user = config.my.username;
        group = "media";
        mode = "2770";
      }
    ];
  };
}
