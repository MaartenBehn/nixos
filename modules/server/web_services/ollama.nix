{
  flake.modules.nixos.server_ollama = { lib, pkgs, config, ... }: {
    zramSwap = {
      enable = true;
      memoryPercent = 50; # Creates ~2GB compressed swap in RAM
    };

    hardware.graphics = {
      enable = true;
      enable32Bit = true;

      # Ensures Vulkan driver ICDs are generated system-wide
      extraPackages = with pkgs; [
        vulkan-loader
        vulkan-validation-layers
        vulkan-extension-layer
      ];
    };

    services.ollama = {
      enable = true;
      acceleration = "vulkan";       
      loadModels = [ ];

      environmentVariables = {
        LD_LIBRARY_PATH = "/run/opengl-driver/lib:${config.hardware.nvidia.package}/lib";
        OLLAMA_FLASH_ATTENTION = "0";
        OLLAMA_MAX_LOADED_MODELS = "1";
        OLLAMA_NUM_PARALLEL = "1";
        OLLAMA_KEEP_ALIVE = "5m"; # Unloads model after 5m of inactivity to free RAM
        OLLAMA_CONTEXT_LENGTH="16384";
        OLLAMA_GPU_OVERHEAD = "250000000";
        OLLAMA_DEBUG = "1";
      };
    };

    services.open-webui = {
      enable = true;

      host = "0.0.0.0";
      port = 8088; 

      environment = {
        OLLAMA_API_BASE_URL = "http://127.0.0.1:11434";
        WEBUI_AUTH = "true";      
      };
    };

    my.web_services."ollama" = {
      domains = "all";
      root = {
        proxyPass = "http://127.0.0.1:11434"; 
        proxyWebsockets = true;    

        extraConfig = ''
          proxy_read_timeout 300s;
          proxy_connect_timeout 300s;
          proxy_send_timeout 300s;
        '';
      };

      locations."/api/" = {
        proxyPass = "http://127.0.0.1:11434";
        extraConfig = ''
          proxy_read_timeout 1800s;
          proxy_send_timeout 1800s;
          proxy_buffering off;
        '';
      };

      locations."/v1/" = {
        proxyPass = "http://127.0.0.1:11434";
        extraConfig = ''
          proxy_read_timeout 1800s;
          proxy_send_timeout 1800s;
          proxy_buffering off;
        '';
      };

      on_demand = {
        startUnits = [ "ollama.service" ];
        stopUnits = [ "ollama.service" ];
        idleTimeout = 1800;
        wakeTimeout = 300;
        check = pkgs.writeScriptBin "on-demand-check-ollama" #fish
          ''
          #!${pkgs.fish}/bin/fish
          ${pkgs.curl}/bin/curl --fail --silent --show-error --max-time 5 \
              --output /dev/null \
              http://127.0.0.1:11434/api/version
          '';
      };
    };

    my.web_services."ai" = {
      domains = "all";
      root = {
        proxyPass = "http://127.0.0.1:8088/"; 
        proxyWebsockets = true;    

        extraConfig = ''
          proxy_read_timeout 1800s;
          proxy_connect_timeout 1800s;
          proxy_send_timeout 1800s;
          send_timeout 1800s;
        '';
      };

      locations."/api/" = {
        proxyPass = "http://127.0.0.1:8088/";
        extraConfig = ''
          proxy_read_timeout 1800s;
          proxy_send_timeout 1800s;
          proxy_buffering off;
        '';
      };

      locations."/ollama/" = {
        proxyPass = "http://127.0.0.1:8088/";
        extraConfig = ''
          proxy_read_timeout 1800s;
          proxy_send_timeout 1800s;
          proxy_buffering off;
        '';
      };

      locations."/ws/" = {
        proxyPass = "http://127.0.0.1:8088/";
        proxyWebsockets = true;
        extraConfig = ''
          proxy_read_timeout 1800s;
          proxy_send_timeout 1800s;
          proxy_buffering off;
        '';
      };

      on_demand = {
        startUnits = [ "ollama.service" "open-webui.service" ];
        stopUnits = [ "open-webui.service" "ollama.service" ];
        idleTimeout = 1800;
        wakeTimeout = 300;
        check = pkgs.writeScriptBin "on-demand-check-ai" #fish
          ''
          #!${pkgs.fish}/bin/fish
          set curl ${pkgs.curl}/bin/curl

          $curl --fail --silent --show-error --max-time 5 \
              --output /dev/null \
              http://127.0.0.1:11434/api/version
          or exit 1

          $curl --fail --silent --show-error --max-time 5 \
              --output /dev/null \
              http://127.0.0.1:8088/health
          or exit 1
          '';
      };
    };

    systemd.services.ollama.wantedBy = lib.mkForce [ ];
    systemd.services.open-webui.wantedBy = lib.mkForce [ ];
  };
}
