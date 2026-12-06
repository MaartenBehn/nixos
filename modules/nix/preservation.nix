{ inputs, ... }: {
  flake.modules.nixos.core = { config, lib, ... }: {
    imports = [
       inputs.preservation.nixosModules.default
    ];

    preservation = {
      enable = lib.mkDefault false;

      preserveAt."/persistent" = {
        directories = [
          "/var/log"
          {
            directory = "/var/lib/nixos";
            inInitrd = true;
          }
          "/var/lib/systemd/timers"
          "/var/lib/systemd/linger"
        ];

        files = [
          {
            file = "/etc/machine-id";
            inInitrd = true;
            how = "symlink";
          }
        ];

        users.${config.username} = {
          directories = [
          ];
          files = [ ];
        };
      };
    };
  };
}
