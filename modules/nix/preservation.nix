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
          "/var/lib/systemd"
          "/var/lib/sops-nix"
          "/etc/ssh"
        ];

        files = [
          {
            file = "/etc/machine-id";
            inInitrd = true;
            how = "symlink";
            configureParent = true;
          }
        ];

        users.${config.my.username} = {
          directories = [
          ];
          files = [ ];
        };
      };
    };

    systemd.tmpfiles.settings."40-large-tmp" = lib.mkIf config.preservation.enable {
      "/persistent/tmp".D = {
        user = "root";
        group = "root";
        mode = "0777";
      };
      # /persistent must be traversable so that symlinked files like
      # /etc/machine-id can be read by non-root users (e.g. messagebus).
      "/persistent".d = {
        user = "root";
        group = "root";
        mode = "0755";
      };
    };
  };

  flake.modules.homeManager.core = { lib, config, pkgs, ... }: {
    home.packages = [
      (pkgs.writeScriptBin "persistent-list-dead" #fish
      ''
        #!${pkgs.fish}/bin/fish
        set -gx PATH "${lib.makeBinPath [ pkgs.util-linux pkgs.gawk pkgs.coreutils pkgs.findutils ]}" $PATH

        set PERSIST_ROOT $argv[1]
        test -n "$PERSIST_ROOT"; or set PERSIST_ROOT /persistent
        set SCAN_ROOTS /etc /var /home /root /srv /opt /usr

        if not test -d "$PERSIST_ROOT"
          echo "Error: '$PERSIST_ROOT' is not a directory." >&2
          exit 1
        end

        set MOUNT_SRCS (findmnt -rn -o SOURCE,FSROOT | awk '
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
        ' | sort -u)

        set SYMLINK_TARGETS
        for link in (find $SCAN_ROOTS -xdev -type l -print0 2>/dev/null | string split0)
          set -l resolved (readlink -f "$link" 2>/dev/null)
          if test -z "$resolved"
            continue
          end
          if test "$resolved" = "$PERSIST_ROOT"; or string match -q -- "$PERSIST_ROOT/*" "$resolved"
            set -a SYMLINK_TARGETS "$resolved"
          end
        end

        function is_bind_mounted
          set -l target $argv[1]
          set -l m
          for m in $MOUNT_SRCS
            if test "$target" = "$m"
              return 0
            end
          end
          return 1
        end

        function is_symlinked
          set -l target $argv[1]
          contains -- "$target" $SYMLINK_TARGETS
        end

        function has_descendant_ref
          set -l dir $argv[1]
          set -l k
          for k in $SYMLINK_TARGETS
            if string match -q -- "$dir/*" "$k"
              return 0
            end
          end
          for k in $MOUNT_SRCS
            if string match -q -- "$dir/*" "$k"
              return 0
            end
          end
          return 1
        end

        # Returns 0 if `current` is empty or contains only unreferenced items
        # (unreferenced files/symlinks or dead folders), 1 if anything inside is live/referenced.
        function walk_dir
          set -l current $argv[1]
          set -l entry
          set -l all_dead 1
          set -l has_entries 0

          for entry in (find "$current" -mindepth 1 -maxdepth 1 -print0 2>/dev/null | sort -z | string split0)
            set has_entries 1

            if is_bind_mounted "$entry"; or is_symlinked "$entry"
              set all_dead 0
              continue
            end

            if test -L "$entry"
              printf 'UNREF_SYMLINK %s\n' "$entry"
            else if test -d "$entry"
              if has_descendant_ref "$entry"
                set all_dead 0
                walk_dir "$entry"; or true
              else
                if walk_dir "$entry"
                  printf 'DEAD_DIR %s\n' "$entry"
                else
                  set all_dead 0
                end
              end
            else
              printf 'UNREF_FILE %s\n' "$entry"
            end
          end

          if test $has_entries -eq 0
            return 0
          end

          test $all_dead -eq 1
        end

        walk_dir "$PERSIST_ROOT"; or true
      '')
    ];
  };
}
