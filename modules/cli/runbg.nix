{
  flake.modules.homeManager.cli = { pkgs, ... }: {
    home.packages = with pkgs; [
      (writeScriptBin "runbg" #fish
      ''
        #!${pkgs.fish}/bin/fish
        if test (count $argv) -eq 0 # $# is number of args
            echo (basename (status filename))": missing command" >&2
            exit 1
        end
        set prog (which "$argv[1]") # see below
        if test -z "$prog"
            echo (basename (status filename))": unknown command: $argv[1]" >&2
            exit 1
        end
        set -e argv[1]                 # remove $1, now $prog, from args
        set -l cmd "$prog" (string escape -- $argv)
        tty -s; and set cmd $cmd "<" /dev/null     # if stdin is a terminal, redirect from null
        tty -s <&1; and set cmd $cmd ">" /dev/null # if stdout is a terminal, redirect to null
        tty -s <&2; and set cmd $cmd "2>&1"        # stderr to stdout (which might not be null)
        eval $cmd &                    # $@ is all args
      '')
    ];
  };
}
