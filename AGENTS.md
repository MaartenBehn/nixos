
Code lives in ./modules
Allways respect the custom my. options.
You can ssh into asus or proxy only via "ssh asus-private" or "ssh proxy-private".
Never try to get root access. Give the user the comands to run as root. 
When giving the user commands use commad "," for non installed packages. 
Rather write wicth comma if you are not shure if a pacjkkage is in path.
write longer shell scripts allways as fish with:
```nix
name = pkgs.writeScriptBin "name" #fish
    ''
    #!${pkgs.fish}/bin/fish
    ...
    '';
```
the usere uses fish as a shell respect that when giving commands to run. 
Use the tools to read files.
Run all commnads with a timeout. 
Spctra shell docs found under https://github.com/spectra-org/shell/tree/master/docs
Example config of the spcrta shell can be found here https://github.com/anders130/dotfiles
