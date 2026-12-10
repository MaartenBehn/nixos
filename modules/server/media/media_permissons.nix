{
  flake.modules.nixos.server = { config, ... }: {
    my.permissions.dataGroups.media = {
      path = "/media";
      owner = config.my.username;
      group = "media";
      dirMode = "2770";
      acl = "rwx";
      umask = "0007";
      # Normalise the existing library on activation. New files are already
      # covered by the setgid bit, the default ACL and the writer UMask, so this
      # can be disabled once the tree has been migrated.
      recursive = true;
    };
  };
}
