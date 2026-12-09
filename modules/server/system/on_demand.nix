{
  flake.modules.nixos.core = { lib, config, pkgs, ... }:
    let
      services = lib.filterAttrs (_: svc: svc.onDemand != null) config.my.web_services;

      systemctl = "${config.systemd.package}/bin/systemctl";

      wakeScript = pkgs.writeScriptBin "on-demand-wake.fish" #fish
        ''
        #!${pkgs.fish}/bin/fish
        set systemctl ${systemctl}
        set units $argv

        if test (count $units) -eq 0
            exit 0
        end

        $systemctl start $units
        set rc $status

        if test $rc -ne 0
            echo "on-demand: failed to start $units" >&2
        end

        exit $rc
      '';

      stopScript = pkgs.writeScriptBin "on-demand-stop.fish" #fish
        ''
        #!${pkgs.fish}/bin/fish
        set systemctl ${systemctl}
        set units $argv

        if test (count $units) -eq 0
            exit 0
        end

        $systemctl stop $units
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
        if svc.onDemand.backend != null
        then svc.onDemand.backend
        else backendFromProxyPass (
          svc.root.proxyPass
            or (throw "my.web_services.<name>.onDemand.backend is required when root.proxyPass is not set")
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
          od = svc.onDemand;
          stopUnits = if od.stopUnits == null then od.startUnits else od.stopUnits;
        in {
          description = "On-demand proxy for ${name}";
          after = [ "network.target" ];
          serviceConfig = {
            Type = "notify";
            ExecStartPre = "${wakeScript}/bin/on-demand-wake.fish ${lib.concatStringsSep " " od.startUnits}";
            ExecStart = "${config.systemd.package}/lib/systemd/systemd-socket-proxyd --exit-idle-time=${toString od.idleTimeout} ${backendFor svc}";
            ExecStopPost = "${stopScript}/bin/on-demand-stop.fish ${lib.concatStringsSep " " stopUnits}";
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
          exec ${sshWakeScript}/bin/on-demand-ssh-wake.fish ${socketPath name} ${toString svc.onDemand.wakeTimeout}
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
            ) svc.onDemand.sshUsers)
          ) services
        );

        environment.etc = lib.mapAttrs' (name: svc: lib.nameValuePair "on-demand/${name}-ssh-rc" (mkSshRc name svc))
          (lib.filterAttrs (_: svc: svc.onDemand.sshUsers != [ ]) services);

        systemd.tmpfiles.rules = lib.optional (services != { }) "d /run/on-demand 0755 root on-demand - -";
      };
    };
}
