{
  flake.modules.nixos.fix_tpm2 =  { ... }: {
    systemd.tpm2.enable = false;
    boot.initrd.systemd.tpm2.enable = false;
    systemd.units."dev-tpmrm0.device".enable = false;
  };
}
