{
  flake-file.inputs = {
    zig.url = "github:mitchellh/zig-overlay";
  };
  
  flake.modules.homeManager.code = { inputs, pkgs, config, ... }: {
    home.packages = (with pkgs; [
      inputs.zig.packages.${config.system_type}.master
      zls
    ]);
  };
}
