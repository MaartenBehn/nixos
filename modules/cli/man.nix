{
  flake.modules.nixos.core = {
    documentation.nixos.enable = false;
    documentation.man.generateCaches = false;
  };

  flake.modules.homeManager.core = {
    programs.man.generateCaches = false;
  };

  flake.modules.nixos.cli-full = { pkgs, lib, config, ... }: {
    documentation.nixos.enable = lib.mkForce true;
    #documentation.man.generateCaches = lib.mkForce true;

    systemd.tmpfiles.settings."50-user-tealdeer" = lib.mkIf config.preservation.enable {
      "/home/${config.my.username}/.config/tealdeer".d = {
        user = config.my.username;
        group = "users";
        mode = "0755";
      };
    };
  };  

  flake.modules.homeManager.cli-full = { pkgs, lib, ... }: {
    #programs.man.generateCaches = lib.mkForce true;
    home.packages = (with pkgs; [    
      bat
    ]);

    home.sessionVariables = {
      MANPAGER = "sh -c 'col -bx | bat -l man -p --color=always'";
    };

    programs.tealdeer = {
      enable = true;

      settings = {
        updates = {
          auto_update_interval_hours = 168; # Update cache weekly (in hours)
        };
        display = {
          compact = false;
          use_code_format = true;
        };
      };
    };

    home.activation.updateTealdeerCache = lib.hm.dag.entryAfter ["writeBoundary"] ''
      $DRY_RUN_CMD ${pkgs.tealdeer}/bin/tldr --update || true
    '';
  };
}
