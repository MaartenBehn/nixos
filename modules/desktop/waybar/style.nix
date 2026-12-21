{
  flake.modules.homeManager.waybar-desktop = let
    custom = {
      font = "JetBrains Mono";
      font_size = "18px";
      font_weight = "bold";
      text_color = "#FBF1C7";
      background_0 = "#1D2021";
      background_1 = "#282828";
      border_color = "#928374";
      red = "#CC241D";
      green = "#98971A";
      yellow = "#FABD2F";
      blue = "#458588";
      magenta = "#B16286";
      cyan = "#689D6A";
      orange = "#D65D0E";
      orange_bright = "#FE8019";
      opacity = "1";
      indicator_height = "2px";
    };
  in
    {
    programs.waybar.style = with custom; ''
      * {
        border: none;
        border-radius: 0px;
        padding: 0;
        margin: 0;
        font-family: ${font};
        font-weight: ${font_weight};
        opacity: ${opacity};
        font-size: ${font_size};
      }

      window#waybar {
        background: #282828;
        border-top: 1px solid #928374;
      }

      tooltip {
        background: ${background_1};
        border: 1px solid ${border_color};
      }
      tooltip label {
        margin: 5px;
        color: ${text_color};
      }

      #workspaces {
        padding-left: 10px;
      }
      #workspaces button {
        color: ${yellow};
        padding-left:  2px;
        padding-right: 2px;
        margin-right: 5px;
      }
      #workspaces button.empty {
        color: ${text_color};
      }
      #workspaces button.active {
        color: ${orange_bright};
      }

      #clock {
        color: ${text_color};
      }

      #tray {
        margin-right: 10px;
        margin-left: 10px;
        color: ${text_color};
      }
      #tray menu {
        background: ${background_1};
        padding: 8px;
      }
      #tray menuitem {
      }

      #memory, #cpu, #battery, #disk, #pulseaudio, #custom-gpu {
        margin-right: 10px;
        margin-left: 10px;
        color: ${text_color};
      }

      #custom-vpn {
        margin-right: 5px;
        margin-left: 5px;
      }

      #custom-scrolling {
        color: ${text_color};
      }

      #custom-notification {
        margin-left: 15px;
        padding-right: 2px;
        margin-right: 5px;
      }

      #custom-launcher {
        font-size: 20px;
        color: ${text_color};
        font-weight: bold;
        margin-left: 15px;
        padding-right: 10px;
      }
    '';
  };
}
