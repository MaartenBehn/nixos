{
  flake.modules.nixos.core = { lib, config, ... }:
    let
      services = lib.filterAttrs (_: svc: svc.onDemand != null) config.my.web_services;
      sshUsers = lib.unique (lib.concatMap (svc: svc.onDemand.sshUsers) (lib.attrValues services));
      enabled = services != { };
    in {
      config = {
        users.groups = lib.optionalAttrs enabled {
          on-demand = { };
        };

        users.users = lib.mkIf enabled (lib.mkMerge (
          lib.optional config.services.nginx.enable {
            nginx.extraGroups = [ "on-demand" ];
          }
          ++ map (user: {
            ${user}.extraGroups = [ "on-demand" ];
          }) sshUsers
        ));
      };
    };
}
