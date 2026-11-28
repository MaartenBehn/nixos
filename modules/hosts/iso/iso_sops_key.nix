{ inputs, ... }: let 
 iso_sops_key_path = "/run/secrets/iso_sops_key"; 
in {
  my.secrets.laptop."iso_sops_key" = {
    bitwarden = { name = "sops iso"; field = "private_key"; };
    owner = "<username>";
    path = iso_sops_key_path;
  };

  my.secrets.iso."iso_sops_key" = {
    bitwarden = { name = "sops iso"; field = "private_key"; };
    owner = "<username>";
  };

  flake.modules.nixos.iso = { config, lib, pkgs, ... }:
    let
      hasKeyFile = builtins.pathExists iso_sops_key_path;
      bakedKey = if hasKeyFile then lib.strings.trim (builtins.readFile iso_sops_key_path) else "";
      keyDir = builtins.dirOf config.sops.age.keyFile;
    in
    {
      imports = [
        inputs.sops-nix.nixosModules.sops
      ];

      systemd.services.install-baked-sops-key = lib.mkIf (bakedKey != "") {
        description = "Provision baked SOPS age key into ${config.sops.age.keyFile}";
        wantedBy = [ "multi-user.target" ];
        before = [ "sops-nix.service" ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
        };
        script = ''
          install -d -m 0700 "${keyDir}"
          cat <<'EOF' > "${config.sops.age.keyFile}"
          ${bakedKey}
          EOF
          chmod 0400 "${config.sops.age.keyFile}"
        '';
      };

      warnings = lib.optional (!hasKeyFile)
        "isoBakedKey: ${iso_sops_key_path} not found; ISO will build without a baked sops age key.";
    };
}
