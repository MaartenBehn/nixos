{ config, ... }: let 
  global_config = config;
in {
  flake.modules.nixos.core = { config, ... }: {
    programs.ssh = {
      extraConfig = ''
        Host *
          StrictHostKeyChecking accept-new
      '';
    };

    systemd.tmpfiles.settings."50-user-ssh" = {
      "/home/${config.my.username}/.ssh".d = {
        user = config.my.username;
        group = "users";
        mode = "0700";
      };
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
        hostname = global_config.my.hosts."asus".local_ip; 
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
        hostname = global_config.my.hosts."pigman".local_ip; 
        user = "stroby";
      };
    }; 
  };
}
