{
  flake.modules.nixos.server = {
    my.backups.music_ellie_minibot = {
      paths = [ "/media/music/Ellie Minibot" ];
      group = "media";
      repos.fritz_behns = {
        externalPath = "/volume1/BackUp/asus_server/ellie_minibot_music";
        startAt = "*-*-* 01:30";
      };
    };
  };
}
