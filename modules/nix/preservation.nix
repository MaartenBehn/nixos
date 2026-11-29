{ inputs, ... }: {
  flake.modules.nixos.core = { config, ... }: {
    imports = [
       inputs.preservation.nixosModules.default
    ];

    preservation = {
      preserveAt."/persistent" = {
        directories = [
          "/var/log"
          {
            directory = "/var/lib/nixos";
            inInitrd = true;
          }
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
            ".ssh"
          ];
          files = [ ];
        };
      };
    };
  };
}
