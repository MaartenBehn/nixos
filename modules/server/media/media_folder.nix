{
  flake.modules.nixos.server = { config, ... }: {
    my.permissions.dataGroups.media = {
      path = "/media";
      owner = config.my.username;
      group = "media";
      dirMode = "2770";
      acl = "rwx";
      umask = "0007";
      recursive = true;
    };

    preservation.preserveAt."/persistent".directories = [ "/media" ];
  };
}
