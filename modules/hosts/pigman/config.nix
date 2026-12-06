{
  hosts.pigman = {
    modules = [
      "core"
      "pigman"
      "preservation"
      "networking"
      "networking_vpn"
      "cli"
      "nvidia"
      "server_base"
      "server_ssh"
      #"server_ollama"
      "fix_tpm2" 
    ];

    local_ip = "192.168.0.8";
    domains.public = null; 
    domains.local = "local";
    build = {
      remote_worker = false;
      maxJobs = 3;
      speedFactor = 2;
      supportedFeatures = [ "kvm" "nixos-test" "big-parallel" "nvidia-gpu" ];
      cores = 12;
    };
  };
}
