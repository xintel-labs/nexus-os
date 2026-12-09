# NEXUS-OS scripted setup

**Summary**: This guide describes the tested scripted setup flow for NEXUS-OS on
a fresh RK3588-based system with IoT LAN support.

---

## Before you start

Make sure you already:

1. flashed and booted Armbian,
2. optionally copied the system to eMMC,
3. installed `git`,
4. cloned the repository into `/srv/nexus-os`.

At this point the scripted setup begins.

## Scripted setup sequence

Run the scripts from `/srv/nexus-os/scripts`.

> [!NOTE]
> The scripts are run in the order shown below.
There is a difference between the full IoT LAN setup and the minimal hostname-only setup.
For the minimal setup, only the hostname is configured, you will define to have
a IOT-LAN in the `s2_init_env_vars.sh` script.
In the full IoT LAN setup, the hostname is configured along with the WiFi
credentials and a DHCP server is installed.


Steps for basic setup:

* `scripts/s1_init_nexus_os.sh`
* `scripts/s2_init_env_vars.sh`
* `scripts/s3_backup_etc_configs.sh`
* `scripts/s4_deploy_configs.sh`
* `scripts/s5_apply_host_configs.sh`

Steps for full IoT LAN setup:

* `scripts/s1_init_nexus_os.sh`
* `scripts/s2_init_env_vars.sh`
* `scripts/networking/s2_init_env_vars_iot.sh`
* `scripts/s3_backup_etc_configs.sh`
* `scripts/networking/s4_deploy_configs.sh`
* `scripts/networking/s5_apply_configs.sh`
* `scripts/networking/s6_validate_configs.sh`
* `scripts/networking/s7_activate_services.sh`

### 1. Install required minimal required packages.

```bash
sh s1_init_nexus_os.sh
```

This installs the required host packages used by NEXUS-OS.


### 2. Create active variables

> [!NOTE]
> To allow the script to identify your LAN interface (IOT-LAN only), make sure
> to attach the ethernet cable to the correct port. It chooses the port witch detects an active connection.

> [!WARNING]
> In case you want to use a WiFi Adapter for the IOT-LAN you need to identify
> `WIFI_INTERFACE`, `WIFI_SSID`, and `WIFI_PASSPHRASE` in advance.
> For Ethernet-only, set `WIFI_INTERFACE=none`.

This command `ip link show` lists the network interfaces on the system. Look for
the WiFi interface you want to use for the IOT-LAN.

```bash
ip link show
```

Then run the setup script to create the active variables:

```bash
sh s2_init_env_vars.sh
```

This creates this file in `/srv/active_setup/`:

- `/srv/active_setup/os-configuration.env` for common configuration variables


For the basic setup, the script currently manages these variables:

```env
# Those Variables get copied to active_setup used by setup scripts
OS_TYPE="debian" # debian/armbian select
# Read in the docs, how to identify which NPU or GPU type you can use for AI models
NPU_TYPE="rk3588" # rk3576/rk3588 select
RAM_SIZE="8gb"
# There are 3 different flavours to install NEXUS-OS. (home,satellite,nexus)
INSTALL_TYPE="home"
IOT_LAN="y/n" # if Yes the setup will create an independent IOT_LAN
MY_HOSTNAME="NEXUS-OS_xxx"
MY_URL="YourDomainName.net"
MY_CLOUDFLARE_TOKEN=""
```

> [!NOTE]
> In case you want to use a WiFi Adapter for the IOT-LAN you need to identify
> `WIFI_INTERFACE`, `WIFI_SSID`, and `WIFI_PASSPHRASE` in advance.
> For Ethernet-only, set `WIFI_INTERFACE=none`.

This command `ip link show` lists the network interfaces on the system. Look for
the WiFi interface you want to use for the IOT-LAN.

```bash
ip link show
```

This creates this file in `/srv/active_setup/`:
If IOT_LAN="y/n" is set to "y", the script will also create this
file in `/srv/active_setup/`:

- `/srv/active_setup/iot-lan_conf.env` for the full IoT LAN setup

```env
WIFI_INTERFACE="none"
WIFI_SSID="NEXUS-IoT-LAN"
WIFI_PASSPHRASE=""
# Additional variables get added during the setup here.
```

### 3. Create the protected initial backup

```bash
sh s3_backup_etc_configs.sh
```

This creates the protected initial backup under:

```text
/srv/backup/etc/initial_setup
```

Only the `/etc` files and directories corresponding to tracked items in `config/` are backed up.

### 4. Create additional timestamped backups when needed

```bash
sh timestamped_backup_etc_configs.sh
```

This creates a dated backup under:

```text
/srv/backup/etc/YYYYMMDD-HHMMSS
```

Use this before later changes or repeated testing.

### 5. Stage the rendered configuration

```bash
sh s4_deploy_configs.sh
```

If IOT_LAN="y/n" is set to "y", the script will run the following script too,
to stage the IoT LAN configuration.

```bash
sh networking/s4_deploy_configs.sh
```

This does **not** write directly into `/etc`.
Instead, it:

- copies static managed config files,
- renders placeholder-based templates,
- stages everything under `/srv/active_setup/etc`.

Review the staged files before applying them.

### 6. Apply the staged configuration

For non-IoT LAN setups, run:

```bash
sh s5_apply_host_configs.sh
```

> [!NOTE]
> The none-IoT LAN setup scripts are now all executed and you need to reboot.

For IoT LAN setups, run:

```bash
sh networking/s5_apply_configs.sh
```

This copies the staged files from `/srv/active_setup/etc` into `/etc`.

### 7. Validate the applied configuration

```bash
sh networking/s6_validate_configs.sh
```

This checks:

- expected files exist,
- no placeholders remain,
- `netplan generate` succeeds in the full setup.

### 8. Activate services and optional NAT rules

```bash
sh networking/s7_activate_services.sh
```

This step:

- reloads `sysctl`,
- applies `netplan`,
- restarts `dnsmasq` and `avahi-daemon` if present (`hostapd` only when WiFi AP is enabled),
- optionally adds the `iptables` NAT / masquerade rules,
- optionally installs `iptables-persistent`.

### 9. Reboot recommended

After the activation step, reboot the system:

```bash
sudo reboot
```

A reboot is strongly recommended after network-related changes.

## Notes and decisions

### Resolver handling

In the IoT LAN setup, NEXUS-OS deploys a plain `/etc/resolv.conf` from the managed `config/resolv.conf` file.
The current tested resolver design uses:

```conf
nameserver 127.0.0.1
nameserver 9.9.9.9
```

This assumes the host uses the local `dnsmasq` instance for DNS and keeps a public
resolver as fallback.

Do not switch `/etc/resolv.conf` to the `systemd-resolved` stub (`127.0.0.53`)
in this setup when `dnsmasq` is already serving local DNS on the host.

### WAN uplink handling

The WAN uplink is now intentionally dynamic.
The netplan config should obtain:

- WAN IP address
- DNS
- default route

from DHCP.

This makes the setup more portable for cloned images and less technical users.


## Continue with Docker setup

After the host-side setup is complete, continue with:

- [NEXUS-OS_SETUP_4_DOCKER](NEXUS-OS_SETUP_4_DOCKER.MD)
- [HOMEPAGE_(DASHBOARD)](HOMEPAGE_%28DASHBOARD%29.MD)
