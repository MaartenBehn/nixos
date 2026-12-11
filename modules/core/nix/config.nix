{
  flake.modules.homeManager.core = { pkgs, ...}: 
    let
      nix-config = pkgs.writeScriptBin "nix-config" #fish
      ''
        #!${pkgs.fish}/bin/fish
        cd ~/nixos 
        nvim . 
        cd - 
      '';

      secrets-config = pkgs.writeScriptBin "secrets-config" #fish
      ''
        #!${pkgs.fish}/bin/fish
        cd ~/nixos/secrets
        sops secrets.yaml 
        cd - 
      '';

      secrets-key = pkgs.writeScriptBin "secrets-key" #fish
      ''
        #!${pkgs.fish}/bin/fish
        mkdir -p ~/.config/sops/age
        nvim ~/.config/sops/age/keys.txt 
      '';
    
    in {
      home.packages = with pkgs; [
        nix-config
        secrets-config
        secrets-key

        sops
      ];
    };
}
