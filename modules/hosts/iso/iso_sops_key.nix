{ inputs, ... }: let 
 iso_sops_key_path = "/run/secrets/iso_sops_key"; 
in {
  my.secrets.core."iso_sops_key" = {
    bitwarden = { name = "sops iso"; field = "private_key"; };
    owner = "<username>";
    path = iso_sops_key_path;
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

      system.activationScripts.setupSecrets.deps = [ "install-baked-sops-key" ];
      
      warnings = lib.optional (!hasKeyFile)
        "isoBakedKey: ${iso_sops_key_path} not found; ISO will build without a baked sops age key.";
    };
}
