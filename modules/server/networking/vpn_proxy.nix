/*
                   ┌─────────┐          tunnel           ┌────────┐                
                   │  proxy  │ ───────────────────────── │  asus  │                
       private     │         │                           │        │   private_local
    ┌────────────► ┼─────────┼─────────────────────────► │        │ ◄──────────┐   
    │  10.1.0.1    │         │               10.1.0.2    │        │ 10.2.0.1   │   
    │  fd00:11::2  │         │               fd00:11::2  │        │ fd00:12::1 │   
    │              │         │                           │        │            │   
    │              │         │ ───────────────────────── │        │            │   
    │              └─────────┘  10.0.0.1     10.0.0.2    └────────┘            │   
    │                           fd00:10::1   fd00:10::2                        │   
    │                                                                          │   
    │                                                                          │   
    │                                ┌──────────┐                              │   
    ├──────────────────────────────► │  laptop  │ ◄────────────────────────────┤   
    │                    10.1.0.3    │          │  10.2.0.2                    │   
    │                    fd00:11::3  └──────────┘  fd00:12::2                  │   
    │                                                                          │   
    │                                ┌──────────┐                              │   
    └──────────────────────────────► │  phone   │ ◄────────────────────────────┘   
                         10.1.0.4    │          │  10.2.0.3                        
                         fd00:11::4  └──────────┘  fd00:12::3 


wg0.conf on proxy

[Interface]
Address = 10.0.0.1/24, fd00:10::1/64
PrivateKey = <key> 
ListenPort = 51820
MTU = 1380

PostUp = sysctl -w net.ipv4.ip_forward=1
PostUp = sysctl -w net.ipv6.conf.all.forwarding=1

PostUp = iptables -t nat -A PREROUTING -i eth0 -p tcp -m multiport --dports 22,80,443,587,25,143,993,465 -j DNAT --to-destination 10.0.0.2
PostUp = ip6tables -t nat -A PREROUTING -i eth0 -p tcp -m multiport --dports 22,80,443,587,25,143,993,465 -j DNAT --to-destination [fd00:10::2]

PostUp = iptables -A FORWARD -p tcp --dport 22 -m conntrack --ctstate NEW -m recent --set --name SSH_RATELIMIT
PostUp = iptables -A FORWARD -p tcp --dport 22 -m conntrack --ctstate NEW -m recent --update --seconds 60 --hitcount 7 --name SSH_RATELIMIT -j DROP

PostUp = ip6tables -A FORWARD -p tcp --dport 22 -m conntrack --ctstate NEW -m recent --set --name SSH6_RATELIMIT
PostUp = ip6tables -A FORWARD -p tcp --dport 22 -m conntrack --ctstate NEW -m recent --update --seconds 60 --hitcount 7 --name SSH6_RATELIMIT -j DROP

PostDown = iptables -t nat -D PREROUTING -i eth0 -p tcp -m multiport --dports 22,80,443,587,25,143,993,465 -j DNAT --to-destination 10.0.0.2 || true
PostDown = ip6tables -t nat -D PREROUTING -i eth0 -p tcp -m multiport --dports 22,80,443,587,25,143,993,465 -j DNAT --to-destination [fd00:10::2] || true

PostDown = iptables -D FORWARD -p tcp --dport 22 -m conntrack --ctstate NEW -m recent --update --seconds 60 --hitcount 7 --name SSH_RATELIMIT -j DROP || true
PostDown = iptables -D FORWARD -p tcp --dport 22 -m conntrack --ctstate NEW -m recent --set --name SSH_RATELIMIT || true

PostDown = ip6tables -D FORWARD -p tcp --dport 22 -m conntrack --ctstate NEW -m recent --update --seconds 60 --hitcount 7 --name SSH6_RATELIMIT -j DROP || true
PostDown = ip6tables -D FORWARD -p tcp --dport 22 -m conntrack --ctstate NEW -m recent --set --name SSH6_RATELIMIT || true

# asus
[Peer]
PublicKey = by9caER0IW6jSFfqNCD6CAN8SddjqB1GP7ylb2r6kw8=
AllowedIPs = 10.0.0.2/32, 10.1.0.2/32, fd00:10::2/128, fd00:11::2/128
PersistentKeepalive = 25


wg1.conf on proxy

[Interface]
Address = 10.1.0.1/24, fd00:11::1/64
PrivateKey = <key>
ListenPort = 51821

# laptop 
[Peer]
PublicKey = +8tnywj+wDGQz8mkJE/9eECh2QBLy7yJwoQpQ6sgsBk=
AllowedIPs = 10.1.0.3/32, fd00:11::3/128
PersistentKeepalive = 25

# phone
[Peer]
PublicKey = LyvcC36v0jZrStd2YnWIFB7iTc0ujwtDlr5C6xYGpQk=
AllowedIPs = 10.1.0.4/32, fd00:11::4/128
PersistentKeepalive = 25
      
*/

{
  my.secrets.proxy = {
    "wireguard_tunnel_proxy_private_key" = {
      bitwarden = { name = "Wireguard Tunnel Proxy"; field = "private_key"; };
      owner = "root";
    };

    "wireguard_private_proxy_private_key" = {
      bitwarden = { name = "Wireguard Private Proxy"; field = "private_key"; };
      owner = "root";
    };
  };

  flake.modules.nixos.proxy = { config, pkgs, ... }: {
    boot.kernel.sysctl = {
      "net.ipv4.ip_forward" = 1;
      "net.ipv6.conf.all.forwarding" = 1;
    };

    networking.firewall = {
      enable = true;
      trustedInterfaces = [ "tunnel_wg" "private_wg" ];
      allowedUDPPorts = [ 51820 51821 ];
    };

    networking.wireguard.interfaces = {
      tunnel_wg = {
        ips = [ "10.0.0.1/24" "fd00:10::1/64" ];
        listenPort = 51820;
        privateKeyFile = config.my.secrets."wireguard_tunnel_proxy_private_key".path;
        mtu = 1380;

        postSetup = ''
          ${pkgs.iptables}/bin/iptables -t nat -A PREROUTING -i eth0 -p tcp -m multiport --dports 22,80,443,587,25,143,993,465 -j DNAT --to-destination 10.0.0.2
          ${pkgs.iptables}/bin/ip6tables -t nat -A PREROUTING -i eth0 -p tcp -m multiport --dports 22,80,443,587,25,143,993,465 -j DNAT --to-destination [fd00:10::2]

          ${pkgs.iptables}/bin/iptables -A FORWARD -p tcp --dport 22 -m conntrack --ctstate NEW -m recent --set --name SSH_RATELIMIT
          ${pkgs.iptables}/bin/iptables -A FORWARD -p tcp --dport 22 -m conntrack --ctstate NEW -m recent --update --seconds 60 --hitcount 7 --name SSH_RATELIMIT -j DROP

          ${pkgs.iptables}/bin/ip6tables -A FORWARD -p tcp --dport 22 -m conntrack --ctstate NEW -m recent --set --name SSH6_RATELIMIT
          ${pkgs.iptables}/bin/ip6tables -A FORWARD -p tcp --dport 22 -m conntrack --ctstate NEW -m recent --update --seconds 60 --hitcount 7 --name SSH6_RATELIMIT -j DROP

          # asus may reach us on a NAT-translated source port instead of 51820.
          # Redirect inbound UDP that isn't already on a WireGuard port to the
          # tunnel port so rekeys/handshakes don't land on a dead port and drop.
          ${pkgs.iptables}/bin/iptables -t nat -A PREROUTING -i eth0 -p udp -m multiport ! --dports 51820,51821 -j REDIRECT --to-ports 51820
        '';

        postShutdown = ''
          ${pkgs.iptables}/bin/iptables -t nat -D PREROUTING -i eth0 -p tcp -m multiport --dports 22,80,443,587,25,143,993,465 -j DNAT --to-destination 10.0.0.2 || true
          ${pkgs.iptables}/bin/ip6tables -t nat -D PREROUTING -i eth0 -p tcp -m multiport --dports 22,80,443,587,25,143,993,465 -j DNAT --to-destination [fd00:10::2] || true

          ${pkgs.iptables}/bin/iptables -D FORWARD -p tcp --dport 22 -m conntrack --ctstate NEW -m recent --update --seconds 60 --hitcount 7 --name SSH_RATELIMIT -j DROP || true
          ${pkgs.iptables}/bin/iptables -D FORWARD -p tcp --dport 22 -m conntrack --ctstate NEW -m recent --set --name SSH_RATELIMIT || true

          ${pkgs.iptables}/bin/ip6tables -D FORWARD -p tcp --dport 22 -m conntrack --ctstate NEW -m recent --update --seconds 60 --hitcount 7 --name SSH6_RATELIMIT -j DROP || true
          ${pkgs.iptables}/bin/ip6tables -D FORWARD -p tcp --dport 22 -m conntrack --ctstate NEW -m recent --set --name SSH6_RATELIMIT || true

          ${pkgs.iptables}/bin/iptables -t nat -D PREROUTING -i eth0 -p udp -m multiport ! --dports 51820,51821 -j REDIRECT --to-ports 51820 || true
        '';

        peers = [
          {
            # asus
            publicKey = "by9caER0IW6jSFfqNCD6CAN8SddjqB1GP7ylb2r6kw8=";
            allowedIPs = [ "10.0.0.2/32" "10.1.0.2/32" "fd00:10::2/128" "fd00:11::2/128" ];
            persistentKeepalive = 25;
          }
        ];
      };

      private_wg = {
        ips = [ "10.1.0.1/24" "fd00:11::1/64" ];
        listenPort = 51821;
        privateKeyFile = config.my.secrets."wireguard_private_proxy_private_key".path;

        peers = [
          {
            # laptop
            publicKey = "+8tnywj+wDGQz8mkJE/9eECh2QBLy7yJwoQpQ6sgsBk=";
            allowedIPs = [ "10.1.0.3/32" "fd00:11::3/128" ];
            persistentKeepalive = 25;
          }
          {
            # phone
            publicKey = "LyvcC36v0jZrStd2YnWIFB7iTc0ujwtDlr5C6xYGpQk=";
            allowedIPs = [ "10.1.0.4/32" "fd00:11::4/128" ];
            persistentKeepalive = 25;
          }
        ];
      };
    };
  };

  my.secrets.asus = {
    "wireguard_tunnel_asus_private_key" = { 
      bitwarden = { name = "Wireguard Tunnel Asus"; field = "private_key";  };
      owner = "root"; 
    };

    "wireguard_private_local_asus_private_key" = { 
      bitwarden = { name = "Wireguard Private Local Asus"; field = "private_key";  };
      owner = "root"; 
    };
  };

  flake.modules.nixos.asus = { config, ... }: {

    networking.firewall = {
      trustedInterfaces = [ "tunnel_wg" "local_wg" ];
      allowedUDPPorts = [ 51822 51823 ];
    };

    networking.wireguard.interfaces = {
      tunnel_wg = {
        ips = [
          "10.0.0.2/32"
          "fd00:10::2/128"
          "10.1.0.2/32"
          "fd00:11::2/128"
        ];
        listenPort = 51822;
        privateKeyFile = config.my.secrets."wireguard_tunnel_asus_private_key".path;
        mtu = 1380;

        # Prevent NixOS from adding 0.0.0.0/0 and ::/0 to the main routing table
        allowedIPsAsRoutes = false;

        postSetup = ''
          # Routes for the tunnel subnets in main table
          ip route replace 10.0.0.0/24 dev tunnel_wg
          ip route replace 10.1.0.0/24 dev tunnel_wg
          ip -6 route replace fd00:10::/64 dev tunnel_wg
          ip -6 route replace fd00:11::/64 dev tunnel_wg

          # Policy routing table 100: send replies from 10.0.0.2 / fd00:10::2 back via tunnel_wg
          ip route replace default dev tunnel_wg table 100
          ip -6 route replace default dev tunnel_wg table 100
          ip rule add from 10.0.0.2/32 lookup 100 priority 100 || true
          ip -6 rule add from fd00:10::2/128 lookup 100 priority 100 || true
        '';

        preShutdown = ''
          ip rule del from 10.0.0.2/32 lookup 100 priority 100 || true
          ip -6 rule del from fd00:10::2/128 lookup 100 priority 100 || true
          ip route flush table 100 || true
          ip -6 route flush table 100 || true
        '';
        
        peers = [
          {
            # proxy
            publicKey = "DpmJigVkK0f+wK7PRWymhxouBAIrqrVdArpMdPTuOkk=";
            endpoint = "138.199.203.38:51820";
            allowedIPs = [ "0.0.0.0/0" "::/0" ];
            persistentKeepalive = 25;
          }
        ];
      };

      local_wg = {
        ips = [ "10.2.0.1/32" "fd00:12::1/128" ];
        listenPort = 51823;
        privateKeyFile = config.my.secrets."wireguard_private_local_asus_private_key".path;

        peers = [
          {
            # laptop
            publicKey = "rcFazibB7nshttMzpY8TIgGHgwFuXkky8+E/zG4knS8=";
            allowedIPs = [ "10.2.0.2/32" "fd00:12::2/128" ];
            persistentKeepalive = 25;
          }
          {
            # phone
            publicKey = "MkVmp26gVpD+weCXVRGpcF0B6z6V5lkjmZzfuxDCRn4=";
            allowedIPs = [ "10.2.0.3/32" "fd00:12::3/128" ];
            persistentKeepalive = 25;
          }
        ];
      };
    };
  };

  my.secrets.pigman = {
    "wireguard_private_local_asus_private_key" = { 
      bitwarden = { name = "Wireguard Private Local Asus"; field = "private_key";  };
      owner = "root";
    };
  };

  flake.modules.nixos.pigman = { config, ... }: {

    networking.firewall = {
      trustedInterfaces = [ "local_wg" ];
      allowedUDPPorts = [ 51823 ];
    };

    networking.wireguard.interfaces = {
      local_wg = {
        ips = [ "10.2.0.1/24" "fd00:12::1/64" ];
        listenPort = 51823;
        privateKeyFile = config.my.secrets."wireguard_private_local_asus_private_key".path;

        peers = [
          {
            # laptop
            publicKey = "rcFazibB7nshttMzpY8TIgGHgwFuXkky8+E/zG4knS8=";
            allowedIPs = [ "10.2.0.2/32" "fd00:12::2/128" ];
            persistentKeepalive = 25;
          }
          {
            # phone
            publicKey = "MkVmp26gVpD+weCXVRGpcF0B6z6V5lkjmZzfuxDCRn4=";
            allowedIPs = [ "10.2.0.3/32" "fd00:12::3/128" ];
            persistentKeepalive = 25;
          }
        ];
      };
    };
  };
}
