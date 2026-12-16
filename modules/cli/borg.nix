{ config, lib, ... }:
let
  global_config = config;
in {
  my.secrets.cli-full."borg_passphrase" = {
    bitwarden = { name = "Borg"; field = "password"; };
    owner = "<username>";
  };

  flake.modules.nixos.cli-full = { config, pkgs, ... }: {
   
    programs.fuse.enable = true;
    programs.fuse.userAllowOther = true;

    users.users.${config.my.username}.extraGroups = [ "fuse" ];

    preservation.preserveAt."/persistent".users.${config.my.username}.directories = [
      ".config/borg"
    ];
  };

  flake.modules.homeManager.cli-full = { pkgs, lib, ... }: 
    let
      backup_folder = "~/backups"; 

      serverHost = lib.findFirst
        (host: builtins.elem "server" global_config.my.hosts.${host}.modules)
        "asus"
        (builtins.attrNames global_config.my.hosts);

      backupJobs = global_config.flake.nixosConfigurations.${serverHost}.config.my.backupJobs;

      sourceMounts = {
        fritz_behns = {
          name = "fritz_behns";
          mountBase = "ssh://Stroby@192.168.178.39/volume1/BackUp/asus_server";
          pathPrefix = "/volume1/BackUp/asus_server";
        };
        proxy = {
          name = "proxy";
          mountBase = "ssh://root@10.1.0.1/backup";
          pathPrefix = "/backup";
        };
        local = {
          name = "asus-private";
          mountBase = "ssh://stroby@10.1.0.2/mnt/Data/backups";
          pathPrefix = "/mnt/Data/backups";
        };
      };

      make_script = job: let
        mount = sourceMounts.${job.source};
        relPath = lib.removePrefix mount.pathPrefix job.externalPath;
        relName = lib.replaceStrings ["/"] ["_"] (lib.removePrefix "/" relPath);
        folder = "${backup_folder}/${mount.name}/${relName}";
        repo = "${mount.mountBase}${relPath}";
        scriptName = "borg_mount_${mount.name}_${relName}";
      in pkgs.writeScriptBin scriptName #fish
        ''
          #!${pkgs.fish}/bin/fish
          set SECRET_PATH "/run/secrets/borg_passphrase"
          set -gx BORG_PASSPHRASE (cat "$SECRET_PATH")
          mkdir -p ${folder}
          set uid (id -u)
          borgfs -o uid=$uid -p ${repo} ${folder}
        '';

      scripts = builtins.map make_script backupJobs;

      borg_import = pkgs.writeScriptBin "borg-import" #fish
      ''
        #!${pkgs.fish}/bin/fish

        if test "$argv[1]" = "-h"; or test "$argv[1]" = "--help"; or test (count $argv) -lt 2
            echo "Usage: sudo borg-import-tar <OLD_REPO_PATH> <NEW_REPO_PATH>"
            echo ""
            echo "Example:"
            echo "  sudo borg-import-tar ssh://root@138.199.203.38/backup/notes /mnt/backups/notes-encrypted"
            exit 1
        end

        set OLD_REPO "$argv[1]"
        set NEW_REPO "$argv[2]"
        set SECRET_PATH "/run/secrets/borg_passphrase"

        set BORG "${pkgs.borgbackup}/bin/borg"
        set JQ "${pkgs.jq}/bin/jq"

        if not test -f "$SECRET_PATH"
            echo "Error: Passphrase secret file not found at $SECRET_PATH" >&2
            exit 1
        end

        set -gx BORG_PASSPHRASE (cat "$SECRET_PATH")

        echo "=== Borg v1 Import ==="
        echo "Old Repo:    $OLD_REPO"
        echo "New Repo:    $NEW_REPO"
        echo "Secret Path: $SECRET_PATH"
        echo "----------------------------------------"

        echo "[1/3] Fetching list of archives from OLD repo..."
        set OLD_ARCHIVES ("$BORG" list --short "$OLD_REPO")

        echo "[2/3] Fetching list of existing archives in NEW repo..."
        set NEW_ARCHIVES ("$BORG" list --short "$NEW_REPO" 2>/dev/null; or true)

        echo "[3/3] Streaming archives via Tar-Pipe..."
        for archive_name in $OLD_ARCHIVES

            # 1. Prüfen, ob Archiv im Ziel-Repo existiert und valide ist
            if printf '%s\n' $NEW_ARCHIVES | grep -qxF "$archive_name"
                echo "--> Checking integrity of existing archive: $archive_name"

                set NFILES ("$BORG" info --json "$NEW_REPO::$archive_name" 2>/dev/null | "$JQ" '.archives[0].stats.nfiles' 2>/dev/null; or echo "0")

                if test "$NFILES" -gt 0
                    echo "    [VALID] $archive_name is intact ($NFILES files). Skipping."
                    continue
                else
                    echo "    [EMPTY/BROKEN] $archive_name has $NFILES files. Deleting..."
                    "$BORG" delete "$NEW_REPO::$archive_name"; or true
                end
            end

            echo "--> Streaming archive: $archive_name"

            "$BORG" export-tar "$OLD_REPO::$archive_name" - | "$BORG" import-tar "$NEW_REPO::$archive_name" -
        end

        echo "Migration completed successfully!"
      '';
    in {
 

      home.packages = (with pkgs; [
        borgbackup
        borg_import
      ] ++ scripts);
    };


}
