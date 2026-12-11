{
  my.secrets.server."borg_server_passphrase" = {
    bitwarden = { name = "Borg"; field = "password"; };
    owner = "borg"; 
  };

  flake.modules.nixos.proxy = { config, ... }: {
    users.users.root.openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOqfY1rBsrJ9FDXzbSdKlh6X0DPzNkbVkLGH7ZovFlQx borg@stroby-asus"
    ];
  };
 
  flake.modules.nixos.server = { 
    # Borg jobs run as user "borg" with the service's group (job option `group`),
    # which becomes the process's primary group. The data therefore only needs to
    # be group-readable (dirs 0750, files 0640). Use `my.permissions` to declare
    # that plus the writer UMask instead of chmod-ing in preHook: preHook runs as
    # borg on a read-only filesystem and cannot change ownership/permissions.
    #
    # For backup to fritz_behns
    # borg users ~/.ssh/id_ed25519.pub must be added to authorized_key in DiskStation
    # https://blog.aaronlenoir.com/2018/05/06/ssh-into-synology-nas-with-ssh-key/

    users.users.borg = {
      isNormalUser = true;
      home = "/var/lib/borg";
      createHome = true;
    };

    # Borg's home holds the client SSH key, known_hosts and its cache/security
    # state. Keep it on the persistent volume and declare it here so disabling
    # this module (underscore prefix) also drops the borg service state.
    preservation.preserveAt."/persistent".directories = [ "/var/lib/borg" ];
  };

  flake.modules.homeManager.server = { pkgs, ... }: let
    borg_status = pkgs.writeScriptBin "borg-status" #fish
    ''
      #!${pkgs.fish}/bin/fish
      set -gx PATH "${pkgs.lib.makeBinPath [ pkgs.systemd pkgs.gawk pkgs.coreutils ]}" $PATH

      echo "=================================================="
      echo "          Borg Backup Jobs Status Report          "
      echo "=================================================="

      set units (systemctl list-units --full --all --no-legend 'borgbackup-job-*.service' | awk '{print $1}')

      if test -z "$units"
        echo "No borgbackup systemd units found."
        exit 0
      end

      for unit in $units
        set active_state (systemctl show -p ActiveState --value "$unit")
        set sub_state (systemctl show -p SubState --value "$unit")
        set result (systemctl show -p Result --value "$unit")
        set exit_code (systemctl show -p ExecMainStatus --value "$unit")

        if test "$result" = "success"; and test "$sub_state" = "dead"
          set status "✅ SUCCESS"
        else if test "$active_state" = "active"
          set status "🔄 RUNNING"
        else
          set status "❌ FAILED (result: $result, exit code: $exit_code)"
        end

        echo ""
        echo "Job:     $unit"
        echo "Status:  $status"

        set last_log (journalctl -u "$unit" -n 1 --no-pager --output=short-iso 2>/dev/null | tail -n 1)
        if test -n "$last_log"
          echo "Last Run: $last_log"
        else
          echo "Last Run: No recent logs found"
        end
        echo "--------------------------------------------------"
      end
    '';
  in {
    home.packages = [
      borg_status
    ];
  };
}
