{ inputs, lib, ... }: {
  flake-file = {
    inputs.flake-file.url = "github:denful/flake-file";
    outputs = "inputs: inputs.flake-parts.lib.mkFlake { inherit inputs; } (inputs.import-tree ./modules)";
  };

  imports = [
    inputs.flake-file.flakeModules.default
  ];
}
