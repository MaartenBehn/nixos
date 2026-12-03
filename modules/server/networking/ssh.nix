{
  flake.modules.nixos.server_ssh = {
    services.openssh = {
      enable = true;
      settings.PasswordAuthentication = false;
      settings.KbdInteractiveAuthentication = false;
      extraConfig = ''
        Match LocalAddress 10.0.0.2,fd00:10::2
            AllowUsers gitlab

        Match LocalAddress *,!10.0.0.2,!fd00:10::2
            AllowUsers gitlab stroby remote_build
  '';
    };
  };
}
