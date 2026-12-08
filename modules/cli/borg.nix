{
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

      repo_folder_to_name = repo_folder: builtins.replaceStrings ["/"] ["_"] repo_folder;
      make_repo = repo_folder: server_name: (
        if server_name == "fritz_behns" then 
          "ssh://Stroby@192.168.178.39/volume1/BackUp/asus_server/${repo_folder}" 
        else if server_name == "proxy" then 
          "ssh://root@138.199.203.38/backup/${repo_folder}"
        else if server_name == "asus-private" then 
          "ssh://stroby@10.1.0.2/mnt/Data/backups/${repo_folder}"
        else throw "Invalid server_name");

      make_script_inner = repo_folder: server_name: folder: pkgs.writeScriptBin "borg_mount_${server_name}_${repo_folder_to_name repo_folder}" #fish
        ''
          #!${pkgs.fish}/bin/fish
          set SECRET_PATH "/run/secrets/borg_passphrase"
          set -gx BORG_PASSPHRASE (cat "$SECRET_PATH")
          mkdir -p ${folder}
          set uid (id -u)
          borgfs -o uid=$uid -p ${make_repo repo_folder server_name} ${folder}
        '';

      make_script = repo_folder: server_name: (make_script_inner repo_folder server_name 
        ("${backup_folder}/${server_name}/${repo_folder_to_name repo_folder}")); 

      servers = [
        "fritz_behns"
        "proxy"
      ];

      actual_folders = builtins.map (name: "actual-server/${name}") [
        "user-files"
        "server-files"
        "user-files-test"
        "server-files-test"
      ];

      both_folders = [
        "notes"
        "none_encryption/notes"
        "sparkyfitness"
        "none_encryption/sparkyfitness"
        "vaultwarden"
        "gitlab"
      ] ++ actual_folders;

      only_fritz_folders = [
        "study"
        "immich"
        "none_encryption/immich"
        "nextcloud"
        "none_encryption/nextcloud"
        "ellie_minibot_music"
      ];

      asus_folders = [
        "behns_photos" 
      ];

      scripts = lib.lists.flatten (
        builtins.map (repo_folder: 
          builtins.map (server_name: 
            make_script repo_folder server_name
          ) servers
        ) both_folders) 
        ++ (builtins.map (repo_folder: 
          make_script repo_folder "fritz_behns"
        ) only_fritz_folders)
        ++ (builtins.map (repo_folder: 
          make_script repo_folder "asus-private"
        ) asus_folders);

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
