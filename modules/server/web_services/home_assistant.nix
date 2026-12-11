{
  my.secrets.server."home_assistant_token" = { 
    bitwarden = { name = "Home Assistant"; field = "key"; };
    owner = "root";
  };

  flake.modules.nixos.server = { pkgs, ... }:
  let
    find_hub_scanner = pkgs.writeTextFile {
    name = "find_hub_scanner";
    executable = true;
    destination = "/bin/find_hub_scanner";
    text = ''
      #!${pkgs.python3}/bin/python3
      import asyncio
      import os
      import time
      import logging
      import requests
      from bleak import BleakScanner

      logging.basicConfig(
        level=logging.INFO,
        format="[%(asctime)s] %(levelname)s %(message)s",
        datefmt="%H:%M:%S"
      )
      log = logging.getLogger("findhub")

      HA_URL        = os.environ.get("HA_URL", "http://localhost:8123")
      HA_TOKEN_FILE = os.environ.get("HA_TOKEN_FILE", "/run/secrets/home_assistant_token")
      SCAN_SECONDS  = int(os.environ.get("SCAN_SECONDS", "10"))
      SEEN_WINDOW   = int(os.environ.get("SEEN_WINDOW", "60"))
      LOOP_INTERVAL = int(os.environ.get("LOOP_INTERVAL", "15"))

      with open(HA_TOKEN_FILE) as f:
        HA_TOKEN = f.read().strip()

      seen_key = 0.0
      seen_wallet = 0.0

      def post_ha(entity: str, state: str, attributes: dict):
        url = f"{HA_URL}/api/states/{entity}"
        headers = {
          "Authorization": f"Bearer {HA_TOKEN}",
          "Content-Type": "application/json",
        }
        payload = {"state": state, "attributes": attributes}
        log.info(f"POST {entity} = {state}")
        try:
          r = requests.post(url, headers=headers, json=payload, timeout=10)
          r.raise_for_status()
          log.info(f"POST ok ({r.status_code})")
        except Exception as e:
          log.error(f"POST failed: {e}")

      def detection_callback(device, advertisement_data):
       
       for uuid, data in advertisement_data.service_data.items():
          if "feaa" in uuid.lower():
            t = hex(data[0])
            eid = data[1:21].hex()
            flag = data[21:22].hex()
            log.info(f"  FMDN frame: addr={device.address} Type={t} EID={eid} FLAG={flag}")
            if "0x41" in t:
              global seen_key
              seen_key = time.time();
              log.info(f"  Key detected!")

            if "0x40" in t: 
              global seen_wallet
              seen_wallet = time.time();
              log.info(f"  Wallet detected!")


      async def scan_cycle():
        log.info(f"Starting scan for {SCAN_SECONDS}s...")
        scanner = BleakScanner(detection_callback=detection_callback)
        await scanner.start()
        await asyncio.sleep(SCAN_SECONDS)
        await scanner.stop()
        log.info("Scan complete")

        now = time.time()
        post_ha("binary_sensor.key_home", "on" if (now - seen_key) <= SEEN_WINDOW else "off", {
          "friendly_name": "Keys",
          "device_class": "presence",
        })

        post_ha("binary_sensor.wallet_home", "on" if (now - seen_wallet) <= SEEN_WINDOW else "off", {
          "friendly_name": "Wallet",
          "device_class": "presence",
        })

      async def main():
        log.info(f"Find Hub scanner starting")
        log.info(f"HA_URL={HA_URL} SCAN_SECONDS={SCAN_SECONDS} SEEN_WINDOW={SEEN_WINDOW} LOOP_INTERVAL={LOOP_INTERVAL}")
        while True:
          try:
            await scan_cycle()
          except Exception as e:
            log.error(f"Scan error: {e}", exc_info=True)
          log.info(f"Sleeping {LOOP_INTERVAL}s...")
          await asyncio.sleep(LOOP_INTERVAL)

      asyncio.run(main())
      '';
    };

    pythonEnv = pkgs.python3.withPackages (ps: with ps; [
      bleak
      requests
    ]);
  in {

    hardware.bluetooth = {
      enable = true;
      powerOnBoot = true;
    };

    # Use dbus-broker (required by HA's bluetooth integration)
    services.dbus.implementation = "broker";

    
    services.home-assistant = {
      enable = true;
      extraComponents = [
        # Components required to complete the onboarding
        "esphome"
        "tasmota"
      ];
      config = {
        # Includes dependencies for a basic setup
        # https://www.home-assistant.io/integrations/default_config/
        default_config = {};

        http = {
          # For extra security set this to only accept connections on localhost if NGINX is on the same machine
          # Uncommenting this will mean that you can only reach Home Assistant using the proxy, not directly via IP from other clients.
          server_host = "127.0.0.1";
          use_x_forwarded_for = true;
          # You must set the trusted proxy IP address so that Home Assistant will properly accept connections
          # Set this to your NGINX machine IP, or localhost if hosted on the same machine.
          trusted_proxies = "127.0.0.1";
        };

        sensor = [
          {
            platform = "derivative";
            source = "sensor.plug_asus_energy_total";
            name = "Asus Power per hour";
            unit_time = "h";
            time_window = "00:30:00";
            #device_class = "energy";
            #state_class = "measurement";
            #unit_of_measurement = "kW";
          }
        ];
      };
    };
   
    my.web_services."home" = {
      domains = "local";
      root = {
        proxyPass = "http://127.0.0.1:8123/";
        proxyWebsockets = true;
      };
    };


    systemd.services.findhub-scanner = {
      description = "Find Hub BLE presence scanner";
      after    = [ "bluetooth.target" "home-assistant.service" "sops-nix.service" ];
      wants    = [ "bluetooth.target" ];
      wantedBy = [ "multi-user.target" ];

      environment = {
        HA_URL        = "http://localhost:8123";
        HA_TOKEN_FILE = "/run/secrets/home_assistant_token";
        SCAN_SECONDS  = "20";
        SEEN_WINDOW   = "400";
        LOOP_INTERVAL = "200";
      };

      serviceConfig = {
        ExecStart  = "${pythonEnv}/bin/python3 ${find_hub_scanner}/bin/find_hub_scanner";
        Restart    = "on-failure";
        RestartSec = "10s";
        User       = "root";
      };  
    };
    preservation.preserveAt."/persistent".directories = [
      {
        directory = "/var/lib/hass";
        user = "hass";
        group = "hass";
        mode = "0755";
      }
      # bluez store (paired devices); enabled above via hardware.bluetooth
      {
        directory = "/var/lib/bluetooth";
        user = "root";
        group = "root";
        mode = "0700";
      }
    ];
  };
}
