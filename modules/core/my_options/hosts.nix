{ lib, config, ... }: let 
  option_defs = {
    username = lib.mkOption {
      type = lib.types.str;
      default = "stroby";
    };

    home = lib.mkOption {
      type = lib.types.str;
    };

    local_ip = lib.mkOption {
      type = lib.types.str;
    };

    domains.public = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
    };

    domains.local = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
    };

    build = {
      remote_worker = lib.mkOption {
        type = lib.types.bool;
        default = false;
      };

      speedFactor = lib.mkOption {
        type = lib.types.int;
        default = 1;
      };

      maxJobs = lib.mkOption {
        type = lib.types.int;
        default = 2;
      };

      local_commands = {
        maxJobs = lib.mkOption {
          type = lib.types.int;
          default = 8;
        };

        cores = lib.mkOption {
          type = lib.types.int;
          default = 8;
        };
      };

      supportedFeatures = lib.mkOption {
        type = lib.types.listOf lib.types.str; 
        default = [ "kvm" "nixos-test" ];
      };

      cores = lib.mkOption {
        type = lib.types.int;
        default = 8;
      };
    };
  };

  setting_options = lib.types.submodule ({ config, ... }: {
    options = option_defs;
    config.home = lib.mkDefault (
      if config.username == "root" then "/root" else "/home/${config.username}"
    );
  });

  config_setting_options = {

    host = lib.mkOption {
      type = lib.types.str;
    };

    system_type = lib.mkOption {
      type = lib.types.str;
    };

  } // option_defs;

  inherit_settings = config: lib.mapAttrs (option_name: _: config.${option_name}) option_defs; 

in {
  options = {
    my.hosts = lib.mkOption {
      type = lib.types.attrsOf setting_options;
    };
  };

  config.flake = {

    # We have to split the setting in ${hostname}_nixos_settings and ${hostname}_homeManager_settings 
    # bcause we need config for ${hostname}_homeManager_settings but ${hostname}_nixos_settings but the setting need to be
    # direct sets fo the settings propergate into other modules like core or server
    modules.nixos = lib.mergeAttrsList (lib.mapAttrsToList (hostname: options: let
      settings = {
        options.my = config_setting_options;
        config.my = {
          host = hostname;
          system_type = options.system;
        } // (inherit_settings options); 
      };
    in {
      "${hostname}_nixos_settings" = settings;
      "${hostname}_homeManager_settings" = { config, ... }: { 
        config.home-manager.users.${config.my.username}.imports = [
          settings 
          {
            my.username = config.my.username;
          }
        ];
      };
    }) config.my.hosts);
  };
}
