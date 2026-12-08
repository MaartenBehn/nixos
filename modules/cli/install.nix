{
  flake.modules.homeManager.cli = { pkgs, ... }: {
    home.packages = with pkgs; [
      (writeScriptBin "make_install_partitions" #fish
      ''
        #!${pkgs.fish}/bin/fish
        sudo -E gnome-disks
        lsblk -o name,FSTYPE,label,size,uuid
      '')
      (writeScriptBin "install_config" #fish
      ''
        #!${pkgs.fish}/bin/fish
        echo config: $argv[1]
        echo root: dev/$argv[2]
        echo boot: dev/$argv[3]

        while true
            read -P "Do you wish to continue? " yn
            switch "$yn"
                case 'y*' 'Y*'
                    break
                case 'n*' 'N*'
                    exit
                case '*'
                    echo "Please answer yes or no."
            end
        end

        echo "--- mounting ---"
        sudo mount /dev/$argv[2] /mnt
        sudo mkdir -p /mnt/boot
        sudo mount /dev/$argv[3] /mnt/boot

        echo "--- swapfile ---"
        sudo dd if=/dev/zero of=/mnt/.swapfile bs=1024 count=2097152 # 2GB size
        sudo chmod 600 /mnt/.swapfile
        sudo mkswap /mnt/.swapfile

        echo "--- nixos-generate-config ---"
        sudo nixos-generate-config --root /mnt

        echo "--- nixos install ---"
        cd ~/.
        git clone https://github.com/MaartenBehn/nixos
        cd nixos

        sudo rm ~/nixos/hardware-configuration.nix
        sudo cp /mnt/etc/nixos/hardware-configuration.nix ~/nixos/hardware-configuration.nix

        sudo chmod o+rx /mnt
        sudo nixos-install --flake .#"$argv[1]" --impure
      '')
      (writeScriptBin "after_install" #fish
      ''
        #!${pkgs.fish}/bin/fish
        sudo swapon /.swapfile

        ssk-keygen
        cat ~/.ssh/id_ed25519.pub

        while true
            read -P "Have you added the key to github.com?" yn
            switch "$yn"
                case 'y*' 'Y*'
                    break
                case 'n*' 'N*'
                    exit
                case '*'
                    echo "Please answer yes or no."
            end
        end

        cd ~/.
        git clone git@github.com:MaartenBehn/nixos.git

        nix-rebuild
      '')
      ];
  };
}
