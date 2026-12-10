{
  flake.modules.nixos.server = { config, ... }: {
    # Notes live in /notes (group "notes", mode 2750 with a read-only ACL).
    # The dump/preparation itself is handled by my.permissions.
    my.backups.notes = {
      paths = [ "/notes" ];
      group = "notes";
      repos = {
        proxy = {
          externalPath = "/backup/notes";
          startAt = "*-*-* 04:10";
        };
        fritz_behns = {
          externalPath = "/volume1/BackUp/asus_server/notes";
          startAt = "*-*-* 04:15";
        };
      };
    };
  };
}
