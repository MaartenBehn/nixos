{ config, ... }: let 
  global_config = config;
in {
  flake.modules.nixos.core = {
    programs.ssh = {
      extraConfig = ''
        Host *
          StrictHostKeyChecking accept-new
      '';
    };
  };

  flake.modules.homeManager.cli.programs.ssh = { 
    enable = true;
    enableDefaultConfig = false;
    settings = {
      ropelab = {
        hostname = "betelgeuse.uberspace.de";
        user = "ropelab";
      };
      behnserver = {
        hostname = "192.168.178.39";
        user = "Stroby";
      };

      asus = {
        hostname = global_config.hosts."asus".local_ip; 
        user = "stroby";
      };

      asus-private = {
        hostname = "10.1.0.2"; 
        user = "stroby";
      };

      proxy = {
        hostname = "138.199.203.38";
        user = "root";
      };

      proxy-private = {
        hostname = "10.1.0.1";
        user = "root";
      };

      txt = {
        hostname = "192.168.178.28";
        user = "root";
      };

      pigman = {
        hostname = global_config.hosts."pigman".local_ip; 
        user = "stroby";
      };
    }; 
  };

  flake.modules.nixos.preservation = { config, ... }: {
    systemd.tmpfiles.settings."50-user-ssh" = {
      "/home/${config.username}/.ssh".d = {
        user = config.username;
        group = "users";
        mode = "0700";
      };
    };  
  };
}
