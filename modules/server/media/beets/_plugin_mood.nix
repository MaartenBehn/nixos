{ lib, pkgs, beets, python3Packages }:
python3Packages.buildPythonApplication rec {
  pname = "mood";
  version = "0.0.1";

  src = pkgs.fetchFromGitHub {
    owner = "MaartenBehn";
    repo = "beets-mood";
    rev = "37bfc356d1b04b2c92b986de4c3c675cc83f86d5";
    hash = "sha256-70T7Mi0TGzkGvDkC9lXEcBCfVmL9wyJhirjVS6CgUqQ=";
  };  
  # src = /home/stroby/dev/beets-mood;

  nativeBuildInputs = [
    beets
  ];

  pyproject = true;
  build-system = [ python3Packages.setuptools ];

  meta = with lib; {
    description = ''
    '';
    homepage = "https://github.com/MaartenBehn/beets-mood";
    maintainers = with maintainers; [ MaartenBehn ];
    license = licenses.mit;
  };
}
