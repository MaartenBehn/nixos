{
  flake.modules.nixos.server = { pkgs, ... }:
    {
      environment.systemPackages = [
        (pkgs.writeScriptBin "acme-force-renew-all" #fish
        ''
          #!${pkgs.fish}/bin/fish

          echo "Stopping nginx..."
          systemctl stop nginx

          echo "Clearing ACME state..."
          for domain in (ls /var/lib/acme/.lego/ 2>/dev/null)
          rm -rf /var/lib/acme/.lego/$domain
          end

          for domain in (ls /var/lib/acme/ | grep -v '^\.' | grep -v 'acme-challenge')
          rm -rf /var/lib/acme/$domain
          end

          echo "Starting ACME renewal services..."
          for svc in (systemctl list-units --type=service --all | grep 'acme-order-renew' | awk '{print $1}' | tr -d ' ')
          systemctl start $svc &
          end

          echo "Restarting nginx..."
          systemctl start nginx

          echo "Checking for failures..."
          set failed 0
          for svc in (systemctl list-units --type=service --all | grep 'acme-order-renew' | awk '{print $1}' | tr -d ' ')
            if not systemctl is-active --quiet "$svc"; and systemctl show "$svc" --property=Result | grep -q 'failed\|exit-code'
              echo "FAILED: $svc"
              journalctl -u "$svc" --no-pager -n 10 | grep -E 'error|Error|failed|Failed|Could not'
              echo "---"
              set failed 1
            end
          end

          if test $failed -eq 0
            echo "All certificates renewed successfully!"
          end
        '')
      ];
    };
}
