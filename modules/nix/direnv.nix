{
  flake.modules.homeManager.core = { pkgs, config, lib, ... }: 
    let 
      init-shell = pkgs.writeScriptBin "init-shell" #fish
      ''
        #!${pkgs.fish}/bin/fish
        rm .envrc; or true
        echo 'use nix' >> .envrc; and direnv allow
      '';

      init-devshell = pkgs.writeScriptBin "init-devshell" #fish
      ''
        #!${pkgs.fish}/bin/fish
        rm -f .envrc
        set INPUT_NAME $argv[1]
        test -n "$INPUT_NAME"; or set INPUT_NAME nixpkgs
        set SYS_REV (nix flake metadata "$FLAKE_PATH" --json | ${lib.getExe pkgs.jq} -r '.locks.nodes.nixpkgs.locked.rev')
        echo "use flake . --override-input $INPUT_NAME nixpkgs/$SYS_REV" >> .envrc
        direnv allow
      ''; 

    in {
      programs.direnv = {
        enable = true;
        nix-direnv.enable = true;
        silent = true;
      };

      home.sessionVariables = {
        FLAKE_PATH = "${config.home.homeDirectory}/nixos";       
      };

      home.packages = [
        init-shell      
        init-devshell     
      ];
    };
}
