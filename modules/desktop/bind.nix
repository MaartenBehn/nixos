{
  flake.modules.homeManager.hyprland = { pkgs, ... }: {
    wayland.windowManager.hyprland.extraConfig = #lua
    ''
      local mainMod = "SUPER"

      local function exec(cmd)
        return hl.dsp.exec_cmd(cmd)
      end

      -- show keybinds list
      hl.bind(mainMod .. " + F1", exec("show-keybinds"))

      -- keybindings
      hl.bind(mainMod .. " + Q", hl.dsp.window.close())
      hl.bind(mainMod .. " + F", hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }))
      hl.bind(mainMod .. " + SHIFT + F", hl.dsp.window.float({ action = "toggle" }))

      -- Program shortcuts
      hl.bind(mainMod .. " + Space", exec("kitty -d $(hyprcwd)"))
      hl.bind(mainMod .. " + B", exec("firefox"))
      hl.bind(mainMod .. " + O", exec("obsidian"))
      hl.bind(mainMod .. " + SHIFT + E", exec("kitty -d $(hyprcwd) -e yazi"))
      hl.bind(mainMod .. " + T", exec("thunderbird"))
      hl.bind(mainMod .. " + SHIFT + V", exec("open_vim_cheat_sheet"))

      -- Other shortcuts
      hl.bind(mainMod .. " + C", exec("hyprpicker -a"))
      hl.bind(mainMod .. " + Z", exec("woomer-current"))

      -- screenshot
      hl.bind("Print", exec("screenshot --copy"))
      hl.bind(mainMod .. " + Print", exec("screenshot --md-copy"))

      -- workspace scrolling
      hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e-1" }))
      hl.bind(mainMod .. " + mouse_up", hl.dsp.focus({ workspace = "e+1" }))

      -- mouse bindings
      hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
      hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })
    '';
  };

  flake.modules.homeManager.spectra = { pkgs, ... }: {
    wayland.windowManager.hyprland.extraConfig = #lua
    ''
      local mainMod = "SUPER"

      local function exec(cmd)
        return hl.dsp.exec_cmd(cmd)
      end

      local function global(name)
        return hl.dsp.global("spectra:" .. name)
      end

      hl.bind(mainMod .. " + D", global("launcher"))
      hl.bind(mainMod .. " + BACKSPACE", global("lock"))
      hl.bind(mainMod .. " + S", global("screenshot"))
      hl.bind(mainMod .. " + SHIFT + S", global("settings"))
      hl.bind("CTRL + SUPER + R", exec("spectra record"))
      hl.bind("ALT + SUPER + R", exec("spectra record --region"))
      hl.bind(mainMod .. " + N", global("history"))
      hl.bind(mainMod .. " + W", global("wallpaper"))
      hl.bind(mainMod .. " + M", exec("spectra music app open"))
      hl.bind(mainMod .. " + E", exec("spectra-files"))

      -- on release, so the modifiers are up when it types
      hl.bind(mainMod .. " + SHIFT + P", global("passwords_fill"), { release = true, description = "spectra:passwords_fill" })

      -- bindr (release-triggered)
      hl.bind("CTRL + SUPER + SHIFT + R", exec("systemctl --user restart spectra.service"), { release = true })

      -- bindl (works while locked)
      hl.bind("XF86MonBrightnessUp", global("brightness_up"), { locked = true })
      hl.bind("XF86MonBrightnessDown", global("brightness_down"), { locked = true })

      -- restore lock
      hl.bind("CTRL + SUPER + BACKSPACE", exec("systemctl --user start spectra.service"), { locked = true })
      hl.bind("CTRL + SUPER + BACKSPACE", exec("spectra lock --wait"), { locked = true })

      -- bindle (locked + repeats while held)
      hl.bind("XF86AudioMute", global("volume_mute"), { locked = true, repeating = true })
      hl.bind("XF86AudioRaiseVolume", global("volume_up"), { locked = true, repeating = true })
      hl.bind("XF86AudioLowerVolume", global("volume_down"), { locked = true, repeating = true })
    '';
  };

  flake.modules.homeManager.waybar-desktop = { pkgs, ... }: {
    wayland.windowManager.hyprland.extraConfig = #lua
    ''
      local mainMod = "SUPER"

      local function exec(cmd)
        return hl.dsp.exec_cmd(cmd)
      end

      hl.bind(mainMod .. " + T", exec("toggle_oppacity"))

      -- System shortcuts
      hl.bind(mainMod .. " + Escape", exec("hyprlock"))
      hl.bind(mainMod .. " + SHIFT + Escape", exec("power-menu"))
      hl.bind(mainMod .. " + D", exec("rofi -show drun || pkill rofi"))
      hl.bind(mainMod .. " + SHIFT + B", exec("toggle_waybar"))
      hl.bind(mainMod .. " + W", exec("wallpaper-picker"))
      hl.bind(mainMod .. " + N", exec("swaync-client -t -sw"))

      -- screenshot
      hl.bind("Print", exec("screenshot --copy"))
      hl.bind(mainMod .. " + Print", exec("screenshot --md-copy"))

      -- clipboard manager
      hl.bind(
        mainMod .. " + V",
        exec("cliphist list | rofi -dmenu -theme-str 'window {width: 50%;} listview {columns: 1;}' | cliphist decode | wl-copy")
      )
    '';
  };
}
