{
  flake.modules.homeManager.cli = { pkgs, ... }: {
    programs.git = {
      enable = true;

      settings = {
        user = {
          name = "Maarten Behn";
          email = "maarten.behn@gmail.com";
        };

        init.defaultBranch = "main";
        credential.helper = "store";
        merge.conflictstyle = "diff3";
        diff.colorMoved = "default";
        pull.rebase = false;
      };
    };

    programs.delta = {
      enable = true;
      enableGitIntegration = true;
      options = {
        line-numbers = true;
        side-by-side = true;
        diff-so-fancy = true;
        navigate = true;
      };
    };

    # https://github.com/jesseduffield/lazygit/blob/master/docs/Config.md
    xdg.configFile."lazygit/config.yml".text = ''
      gui:
        border: single
      git:
        diffRenderers: 
          - delta:
            colorArg: "always"
            command: "delta --paging=never"
    '';

    home.packages = with pkgs; [ 
      lazygit
      gh 
    ];

    home.shellAliases = {
      lgit="lazygit";
      lg="lazygit";
    };
  };

  flake.modules.nixos.cli = { config, lib, ... }: {
    preservation.preserveAt."/persistent".users.${config.my.username} = {
      directories = [
        ".config/gh"
        ".local/state/lazygit"
      ];
    };

    systemd.tmpfiles.settings."50-user-git" = lib.mkIf config.preservation.enable {
      "/home/${config.my.username}/.config/git".d = {
        user = config.my.username;
        group = "users";
        mode = "0755";
      };
      "/home/${config.my.username}/.config/lazygit".d = {
        user = config.my.username;
        group = "users";
        mode = "0755";
      };
    };
  };
}
