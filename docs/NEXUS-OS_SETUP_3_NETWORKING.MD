# NEXUS-OS setup 3 – networking

**Summary**: Reference for the networking configuration used by the NEXUS-OS IoT LAN setup.

---

> [!WARNING]
> This networking layout is currently tested with the scripted setup on the
> [NanoPi R6S](hardware/NANOPi_R6S.MD) and [ReComputer RK3588](hardware/RECOMPUTER_RK3588-30.MD).
> If your board has a different interface layout, adjust the config accordingly.
> We strongly recommend using the scripted setup for configuring networking.

## Networking model

NEXUS-OS uses:

- one WAN interface with DHCP uplink,
- minimal one bridged LAN ports for the IoT LAN,
- optional WiFi AP support through `hostapd`,
- `dnsmasq` for DHCP and DNS on the IoT LAN,
- `iptables` masquerading for internet access from the IoT LAN.

The WAN side is intentionally dynamic.
The host should obtain:

- WAN IP address
- DNS
- default route

via DHCP from the upstream router.

## Requirements

- If you intend to use WiFi for the IoT LAN, you will need to attach a Linux compatible WiFi USB
  stick to the board. Or if your board does have built-in WiFi, you should use this instead.

```bash
# Install additional packages used by the NEXUS-OS setup for IoT LAN components.
echo "Installing IoT LAN components..."
sudo apt install -y hostapd dnsmasq iptables avahi-daemon
```

## Environment variables

For the full setup with IOT-LAN, it is recommended to manage these variables,
even they are only used by the scripts:

This command `ip link show` lists the network interfaces on the system. Look for
the WiFi interface and Ethernet interface you want to use for the IOT-LAN.

```bash
ip link show
```

The template for the env variable you find in `config/iot-lan_conf.env`
Copy this file to `/srv/active_setup/iot-lan_conf.env` and edit it to your needs.

```env
WIFI_INTERFACE="wlx00xxxxxx" # WiFi interface (or none for Ethernet-only)
WIFI_SSID="NEXUS-IoT-LAN"
WIFI_PASSPHRASE=""
ETH_LAN=en... # LAN interface linked to the router
ETH_IOT1=en... # IOT interface 1
ETH_IOT2=en... # IOT interface 2
```

For Ethernet-only (no WiFi AP), set `WIFI_INTERFACE=none`.

## Current managed Netplan config

File:

```text
/etc/netplan/99-iot-lan.yaml
```

Current managed content from `config/netplan/99-iot-lan.yaml`:

```yaml
# /etc/netplan/99-iot-lan.yaml
# attached WiFi USB sticks are handled via hostapd.conf
network:
  version: 2
  renderer: networkd
  ethernets:
    # LAN interface: Connects to your main home router, gets IP, DNS, and default route via DHCP
    {{ETH_LAN}}:
      dhcp4: yes
      dhcp6: yes

    # IOT-LAN interfaces, which will be part of the bridge
    # No IP configuration here, as they are enslaved to the bridge
    {{ETH_IOT1}}: {}
    # {{ETH_IOT2}}: {} remove comment to add third interface to the bridge

  bridges:
    # Bridge for your IoT LAN (wired only)
    br0:
      interfaces:
        - {{ETH_IOT1}}
        # - {{ETH_IOT2}}

      addresses:
        - 192.168.10.1/24 # Static IP for the NanoPi's IoT LAN interface
      nameservers:
        addresses:
          - 9.9.9.9 # Primary DNS server (e.g., Quad9)
          - 1.1.1.1 # Secondary DNS server (e.g., Cloudflare)
      parameters:
        stp: true # Spanning Tree Protocol, generally good for bridges
        forward-delay: 0 # Reduce delay for faster network convergence
```

### Apply and test

```bash
sudo netplan generate
sudo netplan apply
```

Check interfaces and routes:

```bash
ip a
ip r
```

## Current managed hostapd config

File:

```text
/etc/hostapd/hostapd.conf
```

Current managed content from `config/hostapd/hostapd.conf`:

```conf
#### Explicitly state the modern kernel driver
driver=nl80211

#### Your actual WiFi interface name
interface={{WIFI_INTERFACE}}

#### The bridge interface name
bridge=br0

#### Your desired WiFi network name
ssid={{WIFI_SSID}}

#### Wireless mode (g for 2.4GHz)
hw_mode=g

#### Ensure explicit multicast-to-unicast mapping is off if your driver struggles
ap_isolate=0

#### Use a strong WiFi password
wpa_passphrase={{WIFI_PASSPHRASE}}

#### WiFi channel
channel=6
wmm_enabled=1
macaddr_acl=0
auth_algs=1
ignore_broadcast_ssid=0
wpa=2
wpa_key_mgmt=WPA-PSK
rsn_pairwise=CCMP
```

> [!NOTE]
> This file is templated. The placeholders are rendered by the scripted setup
before the file is applied to `/etc`.

## Current managed dnsmasq config

File:

```text
/etc/dnsmasq.d/iot-lan.conf
```

Current managed content from `config/dnsmasq.d/iot-lan.conf`:

```conf
# Listen only on the IoT LAN bridge interface
interface=br0

# Define the DHCP range for your IoT LAN
# Assign IPs from .100 to .200 for 12 hours
dhcp-range=192.168.10.100,192.168.10.200,12h

# Specify the gateway for DHCP clients (the NanoPi's IP on br0)
dhcp-option=3,192.168.10.1

# Specify DNS servers for DHCP clients
dhcp-option=6,9.9.9.9,1.1.1.1

# --- DHCP Reservations for Fixed IPs ---
# MAC address,Name,IP Address
# Reserved IP for [[Energy Concierge]] etc. (04-09)
dhcp-host=ec:71:db:e0:9f:b6,nexus1.local,192.168.10.4

# Example for a Solar Inverter/s (10-19)
# dhcp-host=AA:BB:CC:DD:EE:F1,solar_inverter1,192.168.10.10

# Example for an EV Charger
# dhcp-host=AA:BB:CC:DD:EE:F2,ev_charger1,192.168.10.20

# Example for a Heat Pump
# dhcp-host=AA:BB:CC:DD:EE:F3,heatpump1,192.168.10.30

# Example for a Home Assistant instance (40-49)
# dhcp-host=AA:BB:CC:DD:EE:F4,heatpump1,192.168.10.40

# Example for a Smart Home devices (50-59)
# dhcp-host=AA:BB:CC:DD:EE:F5,heatpump1,192.168.10.50

# Example for Security Cameras (60-69)
# dhcp-host=AA:BB:CC:DD:EE:F6,heatpump1,192.168.10.60
```

Restart after changes:

```bash
sudo systemctl restart dnsmasq
```

## Resolver note

In the IoT LAN setup, NEXUS-OS uses a managed plain `/etc/resolv.conf` from `config/resolv.conf`.
The tested content is:

```conf
# resolv.conf file for dnsmasq with IOT LAN
nameserver 127.0.0.1
nameserver 9.9.9.9
```

This assumes the host resolver should use the local `dnsmasq` instance first and a public fallback second.
Do not point `/etc/resolv.conf` to the `systemd-resolved` stub (`127.0.0.53`)
in this setup, because that conflicts with the local DNS service design.

## Enable IPv4 forwarding

Managed file:

```text
/etc/sysctl.d/packet_forwarding.conf
```

Content:

```conf
net.ipv4.ip_forward=1
```

Apply it:

```bash
sudo sysctl --system
```

## NAT / masquerading


The topology is:

```Text
         WAN (eth0/wan/etc.)
          │
          ▼
         br0  ← AVAI binds here
   ┌──────┴──────┐
   ▼             ▼
IoT LAN      Wi-Fi IoT LAN
(ETH_IOT1)   (WIFI_INTERFACE)
```

All IoT LAN traffic — wired and wireless — is bridged through `br0`. AVAI only
needs to listen on `br0` to serve mDNS/Avahi to the entire IoT LAN. The WAN
interface itself doesn't need to be listed because AVAI isn't serving the WAN
side; it's serving the LAN side, which all flows through the bridge.

To allow the IoT LAN to reach the internet through the WAN uplink:
You need to replace {{ETH_LAN}} with the correct interface name.

```bash
sudo iptables -t nat -A POSTROUTING -o {{ETH_LAN}} -j MASQUERADE
sudo iptables -A FORWARD -i br0 -o {{ETH_LAN}} -j ACCEPT
sudo iptables -A FORWARD -i {{ETH_LAN}} -o br0 -m state --state RELATED,ESTABLISHED -j ACCEPT
```

To persist these rules across reboot, you can install:

```bash
sudo apt install iptables-persistent
```

The scripted setup can also apply these rules for you in `s7_activate_services.sh`.

## Continue

After networking is working, continue with:

- [NEXUS-OS_SETUP_4_DOCKER](NEXUS-OS_SETUP_4_DOCKER.MD)
- [HOMEPAGE_(DASHBOARD)](HOMEPAGE_%28DASHBOARD%29.MD)
