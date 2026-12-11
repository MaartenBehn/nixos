{ ... }: let 
 iso_sops_key_path = "/run/secrets/iso_sops_key"; 
in {
  my.secrets.core."iso_sops_key" = {
    bitwarden = { name = "sops iso"; field = "private_key"; };
    owner = "<username>";
    path = iso_sops_key_path;
  };

  my.secrets.iso."pigman_sops_key" = {
    bitwarden = { name = "sops pigman"; field = "private_key"; };
    owner = "<username>";
  };

  my.secrets.iso."laptop_sops_key" = {
    bitwarden = { name = "sops pigman"; field = "private_key"; };
    owner = "<username>";
  };

  my.secrets.iso."asus_sops_key" = {
    bitwarden = { name = "sops pigman"; field = "private_key"; };
    owner = "<username>";
  };

  my.secrets.iso."proxy_sops_key" = {
    bitwarden = { name = "sops proxy"; field = "private_key"; };
    owner = "<username>";
  };
  
  flake.modules.nixos.iso = { config, lib, pkgs, ... }:
    let
      hasKeyFile = builtins.pathExists iso_sops_key_path;
      bakedKey = if hasKeyFile then lib.strings.trim (builtins.readFile iso_sops_key_path) else "";
      keyDir = builtins.dirOf config.sops.age.keyFile;
    in
    {
      system.activationScripts.install-baked-sops-key = lib.mkIf (bakedKey != "") (
        lib.stringAfter [ "specialfs" ] ''
          install -d -m 0700 "${keyDir}"
          printf '%s\n' ${lib.escapeShellArg bakedKey} > "${config.sops.age.keyFile}"
          chmod 0400 "${config.sops.age.keyFile}"
        ''
      );

      system.activationScripts.setupSecrets.deps = lib.optional (bakedKey != "") "install-baked-sops-key";
      
      warnings = lib.optional (!hasKeyFile)
        "isoBakedKey: ${iso_sops_key_path} not found; ISO will build without a baked sops age key.";
    };

  flake.modules.homeManager.iso = { pkgs, config, ... }: {
    home.packages = [

      (pkgs.writeScriptBin "secrets-key-copy" #fish
      ''
        #!${pkgs.fish}/bin/fish

        set -l HOST ""
        if set -q argv[1]
          set HOST $argv[1]
        end
        set -l TARGET_FILE /mnt/persistent/var/lib/sops-nix/key.txt
        if set -q argv[2]
          set TARGET_FILE $argv[2]
        end

        if test -z "$HOST"
          echo "Usage: secrets-key-copy <hostname> [target_file]"
          echo "Example: secrets-key-copy pigman /mnt/var/lib/sops-nix/key.txt"
          exit 1
        end

        mkdir -p (dirname "$TARGET_FILE")
        chmod 700 (dirname "$TARGET_FILE")
        cp /run/secrets/"$HOST"_sops_key $TARGET_FILE 
        chmod 0400 "$TARGET_FILE"
        
        echo "==> Age key written to $TARGET_FILE"
        echo "==> Public recipient:"
        age-keygen -y "$TARGET_FILE"
      '')
    ];
  };
}
