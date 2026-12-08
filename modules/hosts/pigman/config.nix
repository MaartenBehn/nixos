{
  my.hosts.pigman = {
    modules = [
      "core"
      "pigman"
      "cli"
      "networking"
      "fix_tpm2" 
      "networking_vpn"
      "nvidia"
      "server_base"
      "server_ssh"
      #"server_ollama"
      "hyprland"
      "apps-minimal"
    ];

    local_ip = "192.168.0.8";
    domains.public = null; 
    domains.local = "local";
    build = {
      remote_worker = true;
      maxJobs = 3;
      speedFactor = 2;
      supportedFeatures = [ "kvm" "nixos-test" "big-parallel" "nvidia-gpu" "preservation" ];
      cores = 12;
    };
  };

  flake.modules.nixos.pigman = {
    preservation.enable = true;
  };

  flake.modules.homeManager.pigman = {
    home.sessionVariables.terminal = "kitty";
  };
}
