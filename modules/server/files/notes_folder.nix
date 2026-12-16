{
  flake.modules.nixos.server = {
    my.data_groups.notes = {
      enable = true;
      path = "/notes";
      owner = "syncthing";
      group = "notes";
      dirMode = "2750";
      acl = "r-x";
      # Existing notes already carry the ACL; apply it once for the whole tree
      # and rely on the default ACL for anything new.
      accessAcl = true;
      recursive = true;
    };

    preservation.preserveAt."/persistent".directories = [
      {
        directory = "/notes";
        user = "syncthing";
        group = "notes";
        mode = "2750";
      }
    ];
  };
}
