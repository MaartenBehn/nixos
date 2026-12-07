{ inputs, ... }: {
  flake.modules.nixos.core = { config, lib, ... }: {
    imports = [
      inputs.preservation.nixosModules.default
    ];

    preservation = {
      enable = lib.mkDefault false;

      preserveAt."/persistent" = {
        directories = [
          "/var/log"
          {
            directory = "/var/lib/nixos";
            inInitrd = true;
          }
          "/var/lib/systemd/timers"
          "/var/lib/systemd/linger"
        ];

        files = [
          {
            file = "/etc/machine-id";
            inInitrd = true;
            how = "symlink";
          }
        ];

        users.${config.my.username} = {
          directories = [
          ];
          files = [ ];
        };
      };
    };
  };

  flake.modules.homeManager.core = { lib, config, pkgs, ... }: {
    home.packages = [
      (pkgs.writeShellScriptBin "persistent-list-dead" ''
        #!/usr/bin/env bash
        set -euo pipefail

        export PATH="${lib.makeBinPath [ pkgs.util-linux pkgs.gawk pkgs.coreutils pkgs.findutils ]}:$PATH"

        PERSIST_ROOT="''${1:-/persistent}"
        SCAN_ROOTS=(/etc /var /home /root /srv /opt /usr)

        if [[ ! -d "$PERSIST_ROOT" ]]; then
          echo "Error: '$PERSIST_ROOT' is not a directory." >&2
          exit 1
        fi

        mapfile -t MOUNT_SRCS < <(
          findmnt -rn -o SOURCE,FSROOT | awk '
            {
              src = $1
              fsroot = $2
              # Strip bracketed subpath from SOURCE if present, e.g. /dev/nvme0n1p2[/var/log]
              sub(/\[.*\]$/, "", src)
              if (fsroot != "" && fsroot != "/") {
                print fsroot
              }
              if ($1 ~ /\[.*\]$/) {
                subpath = $1
                sub(/^.*\[/, "", subpath)
                sub(/\]$/, "", subpath)
                print subpath
              }
            }
          ' | sort -u
        )

        declare -A SYMLINK_TARGETS=()
        while IFS= read -r -d "" link; do
          resolved=$(readlink -f "$link" 2>/dev/null || true)
          if [[ -n "$resolved" && ( "$resolved" == "$PERSIST_ROOT" || "$resolved" == "$PERSIST_ROOT/"* ) ]]; then
            SYMLINK_TARGETS["$resolved"]=1
          fi
        done < <(find "''${SCAN_ROOTS[@]}" -xdev -type l -print0 2>/dev/null || true)

        is_bind_mounted() {
          local target="$1"
          local m
          for m in "''${MOUNT_SRCS[@]}"; do
            if [[ "$target" == "$m" ]]; then
              return 0
            fi
          done
          return 1
        }

        is_symlinked() {
          local target="$1"
          [[ -n "''${SYMLINK_TARGETS[$target]+x}" ]]
        }

        has_descendant_ref() {
          local dir="$1"
          local k
          for k in "''${!SYMLINK_TARGETS[@]}"; do
            if [[ "$k" == "$dir/"* ]]; then
              return 0
            fi
          done
          for k in "''${MOUNT_SRCS[@]}"; do
            if [[ "$k" == "$dir/"* ]]; then
              return 0
            fi
          done
          return 1
        }

        # Returns 0 if `current` is empty or contains only unreferenced items
        # (unreferenced files/symlinks or dead folders), 1 if anything inside is live/referenced.
        walk_dir() {
          local current="$1"
          local entry
          local all_dead=1
          local has_entries=0

          while IFS= read -r -d "" entry; do
            has_entries=1

            if is_bind_mounted "$entry" || is_symlinked "$entry"; then
              all_dead=0
              continue
            fi

            if [[ -L "$entry" ]]; then
              printf 'UNREF_SYMLINK %s\n' "$entry"
            elif [[ -d "$entry" ]]; then
              if has_descendant_ref "$entry"; then
                all_dead=0
                walk_dir "$entry" || true
              else
                if walk_dir "$entry"; then
                  printf 'DEAD_DIR %s\n' "$entry"
                else
                  all_dead=0
                fi
              fi
            else
              printf 'UNREF_FILE %s\n' "$entry"
            fi
          done < <(find "$current" -mindepth 1 -maxdepth 1 -print0 2>/dev/null | sort -z)

          if (( has_entries == 0 )); then
            return 0
          fi

          (( all_dead == 1 ))
        }

        walk_dir "$PERSIST_ROOT" || true
      '')
    ];
  };
}
