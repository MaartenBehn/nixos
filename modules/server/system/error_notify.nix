{
  flake.modules.nixos.server = { pkgs, lib, ... }: 
  let
    unit_status = pkgs.writeScriptBin "unit_status" #fish
    ''
      #!${pkgs.fish}/bin/fish
      set UNIT $argv[1]

      set EXTRA ""
      if set -q argv[2]
        set EXTRA (string join \n $argv[2..-1])
        set EXTRA "$EXTRA"(echo | string collect -N)
      end

      set UNITSTATUS (systemctl status $UNIT)

      curl http://localhost:8090/status -d "
      Status report for unit: $UNIT
      $EXTRA

      $UNITSTATUS
      "    
      '';
    in {
      systemd.services = {
        "unit-status@" = {
          description = "Send status report for failed service %i";
          path = with pkgs; [ systemd curl ];

          serviceConfig.ExecStart = "${unit_status}/bin/unit_status %I 'Host: %H'";
          after = [ "network.target" ];
        };

        "allways-fails" = {
          script = "exit -1";
          onFailure = [ "unit-status@%n.service" ];
        };
      }; 
    };
}
