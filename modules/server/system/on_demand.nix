{
  flake.modules.nixos.core = { lib, config, pkgs, ... }:
    let
      services = lib.filterAttrs (_: svc: svc.on_demand != null) config.my.web_services;

      systemctl = "${config.systemd.package}/bin/systemctl";

      statusScript = pkgs.writeScriptBin "on-demand-status" #fish
        ''
        #!${pkgs.fish}/bin/fish
        set name $argv[1]
        set state $argv[2]
        set timeout $argv[3]

        if test -z "$timeout"
            set timeout 0
        end

        set dir /run/on-demand
        mkdir -p $dir
        set now (date +%s)
        set startedf "$dir/$name.started"

        # A wake cycle begins at "waking" and ends at "idle". Resetting the
        # timestamp at both ends (instead of deleting the file on idle) keeps
        # elapsed time stable for the whole cycle and avoids a later status
        # write silently restarting the counter at zero mid-cycle.
        if test "$state" = waking -o "$state" = idle
            set started $now
            printf '%s\n' $now > $startedf
        else if test -f $startedf
            set started (cat $startedf)
        else
            set started $now
            printf '%s\n' $now > $startedf
        end

        set elapsed (math $now - $started)

        if test $elapsed -lt 0
            set elapsed 0
        end

        set tmp "$dir/$name.status.tmp"
        printf '{"service":"%s","state":"%s","elapsed":%s,"wakeTimeout":%s,"updated":%s}\n' \
            $name $state $elapsed $timeout $now > $tmp
        chmod 0644 $tmp
        mv -f $tmp "$dir/$name.status"
      '';

      # Snapshot the systemd unit graph for the units being started, decorated
      # with live state. The start page renders this as a Wants tree.
      unitsScript = pkgs.writeScriptBin "on-demand-units.fish" #fish
        ''
        #!${pkgs.fish}/bin/fish
        set name $argv[1]
        set roots $argv[2..-1]
        set dir /run/on-demand
        set systemctl ${systemctl}
        set jq ${pkgs.jq}/bin/jq
        mkdir -p $dir
        set now (date +%s)

        set -g names
        function add_names
            for line in $argv
                set -l m (string match -r '^ *(.*)$' -- $line)
                set -l u $m[2]
                if test -n "$u"; and not contains -- $u $names
                    set -a names $u
                end
            end
        end
        add_names $roots
        add_names ($systemctl list-dependencies --plain --no-pager --all $roots 2>/dev/null)

        set statesf "$dir/$name.states.tmp"
        $systemctl list-units --all --output=json --no-pager > $statesf

        set showf "$dir/$name.show.tmp"
        $systemctl show --no-pager -p Id -p Wants -p Requires -p LoadState -- $names > $showf 2>/dev/null

        set -g edges
        set -g cur
        for line in (cat $showf)
            if string match -q 'Id=*' -- $line
                set cur (string sub -s 4 -- $line)
            else if string match -q 'Wants=*' -- $line
                for dep in (string split ' ' -- (string sub -s 7 -- $line))
                    if test -n "$dep"; and test -n "$cur"
                        set -a edges (string join \t -- wants $cur $dep)
                    end
                end
            else if string match -q 'Requires=*' -- $line
                for dep in (string split ' ' -- (string sub -s 10 -- $line))
                    if test -n "$dep"; and test -n "$cur"
                        set -a edges (string join \t -- wants $cur $dep)
                    end
                end
            else if string match -q 'LoadState=*' -- $line
                if test -n "$cur"
                    set -a edges (string join \t -- load $cur (string sub -s 11 -- $line))
                end
            end
        end

        set prunejson '["sysinit.target","basic.target","multi-user.target","graphical.target","rescue.target","emergency.target","shutdown.target","reboot.target","poweroff.target","halt.target","kexec.target","final.target","local-fs.target","local-fs-pre.target","remote-fs.target","remote-fs-pre.target","swap.target","cryptsetup.target","network.target","network-pre.target","network-online.target","nss-lookup.target","nss-user-lookup.target","time-set.target","time-sync.target","sockets.target","timers.target","paths.target","slices.target","system.slice","user.slice","machine.slice","init.scope","-.slice","-.mount","dev-hugepages.mount","dev-mqueue.mount","sys-fs-fuse-connections.mount","sys-kernel-config.mount","sys-kernel-debug.mount","sys-kernel-tracing.mount","systemd-journald.socket","systemd-journald.service"]'

        set mergedf "$dir/$name.merged.tmp"
        set rootsjson ($jq -nc '$ARGS.positional' --args $roots)
        printf '%s\n' $edges | $jq -R -s --slurpfile st $statesf --argjson roots "$rootsjson" --argjson prune "$prunejson" '
          ($st[0] | map({(.unit): {active, sub, description: (.description // "")}}) | add // {}) as $state
          | (split("\n") | map(select(length > 0) | split("\t") | {kind: .[0], from: .[1], to: .[2]})) as $E
          | ($E | map(select(.kind == "wants")) | group_by(.from) | map({(.[0].from): map(.to)}) | add // {}) as $fadj
          | ($E | map(select(.kind == "load")) | map({(.from): .to}) | add // {}) as $loads
          | def walk($rs; $adj; $pr):
              {stack: ([ $rs[] | {unit: ., depth: 0} ] | reverse), seen: {}, out: []}
              | until(.stack | length == 0;
                  .stack[-1] as $n | .stack = .stack[:-1]
                  | if .seen[$n.unit] then .
                    else
                      .seen[$n.unit] = true
                      | if ($pr | index($n.unit)) != null and ($rs | index($n.unit)) == null then .
                        else
                          .out += [$n]
                          | .stack += [ (($adj[$n.unit] // []) | reverse | .[]) | {unit: ., depth: ($n.depth + 1)} ]
                        end
                    end)
              | .out;
            walk($roots; $fadj; $prune) as $fw
          | ($fw | map(. + {dir: "wants"}))
          | map(. + {active: ($state[.unit].active // "unknown"), sub: ($state[.unit].sub // "unknown"), load: ($loads[.unit] // "unknown"), description: ($state[.unit].description // "")})
          # Drop dangling references to units that do not exist (not-found).
          | map(select(.load != "not-found" or .depth == 0))
        ' > $mergedf

        set tmp "$dir/$name.units.tmp"
        $jq -nc --arg service "$name" --argjson updated $now --slurpfile units $mergedf \
            '{service: $service, updated: $updated, units: $units[0]}' > $tmp
        chmod 0644 $tmp
        mv -f $tmp "$dir/$name.units"
        rm -f $statesf $showf $mergedf
      '';

      wakeScript = pkgs.writeScriptBin "on-demand-wake.fish" #fish
        ''
        #!${pkgs.fish}/bin/fish
        set systemctl ${systemctl}
        set st ${statusScript}/bin/on-demand-status
        set us ${unitsScript}/bin/on-demand-units.fish
        set name $argv[1]
        set timeout $argv[2]
        set units $argv[3..-1]

        $st $name waking $timeout

        if test (count $units) -eq 0
            exit 0
        end

        # Queue the start jobs without blocking so the readiness loop below can
        # report progress (and refresh the unit tree) while they run.
        $systemctl start --no-block $units
        set rc $status

        if test $rc -ne 0
            echo "on-demand: failed to start $units" >&2
        end

        $us $name $units

        exit $rc
      '';

      waitScript = pkgs.writeScriptBin "on-demand-wait.fish" #fish
        ''
        #!${pkgs.fish}/bin/fish
        # Usage: on-demand-wait.fish <check-executable> <timeout-seconds> <name> <units...>
        set check $argv[1]
        set timeout $argv[2]
        set name $argv[3]
        set units $argv[4..-1]
        set st ${statusScript}/bin/on-demand-status
        set us ${unitsScript}/bin/on-demand-units.fish

        set deadline (math (date +%s) + $timeout)

        while true
            $st $name checking $timeout
            if test (count $units) -gt 0
                $us $name $units
            end
            $check >/dev/null 2>&1
            if test $status -eq 0
                $st $name ready $timeout
                exit 0
            end

            if test (date +%s) -ge $deadline
                $st $name failed $timeout
                echo "on-demand: readiness check failed: $check" >&2
                exit 1
            end

            sleep 2
        end
      '';

      checkExe = check:
        lib.getExe' check (check.meta.mainProgram or (lib.getName check));

      stopScript = pkgs.writeScriptBin "on-demand-stop.fish" #fish
        ''
        #!${pkgs.fish}/bin/fish
        set systemctl ${systemctl}
        set st ${statusScript}/bin/on-demand-status
        set name $argv[1]
        set units $argv[2..-1]

        if test "$SERVICE_RESULT" = success
            set state idle
        else
            set state failed
        end

        if test (count $units) -gt 0
            $systemctl stop $units
        end

        $st $name $state 0
      '';

      sshWakeScript = pkgs.writeScriptBin "on-demand-ssh-wake.fish" #fish
        ''
        #!${pkgs.fish}/bin/fish
        # Usage: on-demand-ssh-wake.fish <wake-socket> <timeout-seconds>
        #
        # Connecting to the wake socket triggers the socket-activated proxy. The
        # proxy is only started once the service is ready, so this request is
        # stalled until the backend can be reached.
        set sock $argv[1]
        set timeout $argv[2]

        ${pkgs.curl}/bin/curl --silent --output /dev/null \
            --max-time $timeout \
            --unix-socket $sock \
            http://localhost/

        exit 0
      '';

      backendFromProxyPass = proxyPass:
        let
          withoutScheme = lib.removePrefix "https://" (lib.removePrefix "http://" proxyPass);
          withoutSlash = lib.removeSuffix "/" withoutScheme;
        in
          if lib.hasPrefix "unix:" withoutSlash
          then lib.removePrefix "unix:" withoutSlash
          else withoutSlash;

      backendFor = svc:
        if svc.on_demand.backend != null
        then svc.on_demand.backend
        else backendFromProxyPass (
          svc.root.proxyPass
            or (throw "my.web_services.<name>.on_demand.backend is required when root.proxyPass is not set")
        );

      socketPath = name: "/run/on-demand/${name}.sock";

      mkSocket = name: {
        description = "On-demand wake socket for ${name}";
        wantedBy = [ "sockets.target" ];
        socketConfig = {
          ListenStream = socketPath name;
          SocketMode = "0660";
          SocketGroup = "on-demand";
        };
      };

      mkService = name: svc:
        let
          od = svc.on_demand;
          stopUnits = if od.stopUnits == null then od.startUnits else od.stopUnits;
        in {
          description = "On-demand proxy for ${name}";
          after = [ "network.target" ];
          path = [ pkgs.coreutils ];
          serviceConfig = {
            Type = "notify";
            ExecStartPre = [
              "${wakeScript}/bin/on-demand-wake.fish ${name} ${toString od.wakeTimeout} ${lib.concatStringsSep " " od.startUnits}"
            ] ++ lib.optional (od.check != null)
              "${waitScript}/bin/on-demand-wait.fish ${checkExe od.check} ${toString od.wakeTimeout} ${name} ${lib.concatStringsSep " " od.startUnits}";
            ExecStart = "${config.systemd.package}/lib/systemd/systemd-socket-proxyd --exit-idle-time=${toString od.idleTimeout} ${backendFor svc}";
            ExecStopPost = "${stopScript}/bin/on-demand-stop.fish ${name} ${lib.concatStringsSep " " stopUnits}";
            TimeoutStartSec = "${toString (od.wakeTimeout + 60)}s";
            TimeoutStopSec = "300s";
          };
        };

      sshRcSetupScript = pkgs.writeScriptBin "on-demand-ssh-rc-setup.fish" #fish
        ''
        #!${pkgs.fish}/bin/fish
        set home $argv[1]
        set user $argv[2]
        set group $argv[3]
        set target $argv[4]

        ${pkgs.coreutils}/bin/install -d -m 0750 -o $user -g $group (${pkgs.coreutils}/bin/dirname $home)
        ${pkgs.coreutils}/bin/install -d -m 0750 -o $user -g $group $home
        ${pkgs.coreutils}/bin/install -d -m 0700 -o $user -g $group $home/.ssh
        ${pkgs.coreutils}/bin/ln -sfn $target $home/.ssh/rc
      '';

      mkSshRc = name: svc: {
        mode = "0755";
        text = ''
          #!/bin/sh
          exec ${sshWakeScript}/bin/on-demand-ssh-wake.fish ${socketPath name} ${toString svc.on_demand.wakeTimeout}
        '';
      };

      mkSshRcService = name: svc: user: {
        description = "Install on-demand SSH rc for ${user} (${name})";
        wantedBy = [ "multi-user.target" ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
        };
        script = "${sshRcSetupScript}/bin/on-demand-ssh-rc-setup.fish ${config.users.users.${user}.home} ${user} ${config.users.users.${user}.group} /etc/on-demand/${name}-ssh-rc";
      };
    in {
      config = {
        systemd.sockets = lib.mapAttrs' (name: _: lib.nameValuePair "on-demand-${name}" (mkSocket name)) services;

        systemd.services = lib.mkMerge (
          [ (lib.mapAttrs' (name: svc: lib.nameValuePair "on-demand-${name}" (mkService name svc)) services) ]
          ++ lib.mapAttrsToList (name: svc:
            lib.listToAttrs (map (user:
              lib.nameValuePair "on-demand-${name}-ssh-rc-${user}" (mkSshRcService name svc user)
            ) svc.on_demand.sshUsers)
          ) services
        );

        environment.etc = lib.mapAttrs' (name: svc: lib.nameValuePair "on-demand/${name}-ssh-rc" (mkSshRc name svc))
          (lib.filterAttrs (_: svc: svc.on_demand.sshUsers != [ ]) services);

        systemd.tmpfiles.rules = lib.optional (services != { }) "d /run/on-demand 0755 root on-demand - -";
      };
    };
}
