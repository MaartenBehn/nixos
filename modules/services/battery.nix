{
  flake.modules.nixos.battery = { ... }: {
    services.upower = {
      enable = true;
    };

    preservation.preserveAt."/persistent".directories = [
      {
        directory = "/var/lib/upower";
        user = "root";
        group = "root";
        mode = "0755";
      }
    ];
  };

  flake.modules.homeManager.battery-hyprland-notifications = { pkgs, config, ... }:
    let
      battery_monitor = pkgs.writeScriptBin "battery_monitor" #fish
      ''
        #!${pkgs.fish}/bin/fish
        set BATTERY (upower -e | grep -i battery | head -1)
        set NOTIFIED_15 false
        set NOTIFIED_10 false
        set NOTIFIED_5 false

        while true
          set LEVEL (upower -i "$BATTERY" | grep percentage | grep -oP '\d+')
          set STATE (upower -i "$BATTERY" | grep state | awk '{print $2}')

          if test "$STATE" = discharging
            if test "$LEVEL" -le 5; and test "$NOTIFIED_5" = false
              notify-send \
              --urgency=critical \
              --app-name="Power Monitor" \
              "Battery Critical" \
              "Battery at $LEVEL%. Plug in now!"
              set NOTIFIED_5 true
              set NOTIFIED_10 true
              set NOTIFIED_15 true

            else if test "$LEVEL" -le 10; and test "$NOTIFIED_10" = false
              notify-send \
              --urgency=normal \
              --app-name="Power Monitor" \
              "Battery Low" \
              "Battery at $LEVEL%."
              set NOTIFIED_10 true
              set NOTIFIED_15 true

            else if test "$LEVEL" -le 15; and test "$NOTIFIED_15" = false
              notify-send \
              --urgency=low \
              --app-name="Power Monitor" \
              "Battery Warning" \
              "Battery at $LEVEL%."
              set NOTIFIED_15 true
            end
          else
            # Reset all flags when charging or full
            set NOTIFIED_15 false
            set NOTIFIED_10 false
            set NOTIFIED_5 false
          end

          sleep 60
        end
      '';
    in {

      wayland.windowManager.hyprland.extraConfig = #lua
      ''
        hl.on("hyprland.start", function()
          hl.exec_cmd("sleep 0.6 && battery_monitor")
        end)
      '';
      home.packages = (with pkgs; [ 
        battery_monitor
      ]);
    };

    flake.modules.nixos.battery-server-notifications = { pkgs, ... }: let
      batteryListener = pkgs.writeScriptBin "battery-listener" #fish
      ''
        #!${pkgs.fish}/bin/fish

        # Get battery path
        set BAT_PATH (upower -e | grep BAT)

        # Initialize last sent 10% step
        set NEXT_SENT 100

        # Poll interval in seconds
        set INTERVAL 30

        while true
          set BAT_INFO (upower -i "$BAT_PATH")
          set PERC (echo "$BAT_INFO" | awk '/percentage/ {gsub("%",""); print $2}')
          set STATE (echo "$BAT_INFO" | awk '/state/ {print $2}')

          echo "$STATE $PERC%"

          if test "$STATE" = discharging

            if test "$PERC" -le "$NEXT_SENT"; and test "$PERC" -le 98
              curl -s http://localhost:8090/status -d "Server Power at $PERC%"
              set NEXT_SENT (math "$PERC - 10")
            end
          else
            set NEXT_SENT (math "$PERC - 10")
          end

          # Wait before next check
          sleep $INTERVAL
        end
        '';
    in {
      systemd.services.batteryListener = {
        description = "Battery D-Bus listener for low/critical alerts";
        after = [ "upower.service" ];
        wants = [ "upower.service" ];
        wantedBy = [ "multi-user.target" ];


        path = with pkgs; [
          batteryListener
          upower
          dbus
          gawk
          curl
        ];
        script = "battery-listener";

        serviceConfig = {
          Type = "simple";
          Restart = "always";
          RestartSec = 10;
        };
      };
    };
}
