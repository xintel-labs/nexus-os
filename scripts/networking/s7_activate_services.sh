#!/bin/sh
set -eu
# Step 7: activate applied network-related configuration and optional NAT rules.

case "${0##*/}" in
  sh|dash|bash)
    echo "Error: do not source this script. Run it with 'sh s7_activate_services.sh' or './s7_activate_services.sh'." >&2
    return 1 2>/dev/null || exit 1
    ;;
esac


ACTIVE_SETUP_DIR="/srv/active_setup"
IOT_LAN_ACTIVE_FILE="$ACTIVE_SETUP_DIR/iot-lan_conf.env"

if [ ! -f "$IOT_LAN_ACTIVE_FILE" ]; then
  echo "This script is only needed for a IOT-LAN Setup"
  exit 0
fi


if [ -f "$IOT_LAN_ACTIVE_FILE" ]; then
  mode="full"
else
  echo "Error: no active setup file found in $ACTIVE_SETUP_DIR" >&2
  exit 1
fi

restart_service_if_present() {
  service_name="$1"
  if systemctl list-unit-files "$service_name.service" >/dev/null 2>&1; then
    echo "Restarting $service_name..."
    systemctl restart "$service_name"
    systemctl enable "$service_name" >/dev/null 2>&1 || true
    systemctl --no-pager --full status "$service_name" | sed -n '1,5p'
  else
    echo "Skipping $service_name: service not installed."
  fi
}

apply_nat_rules() {
  if [ -f "$IOT_LAN_ACTIVE_FILE" ]; then
    echo "Loading variables from $IOT_LAN_ACTIVE_FILE"
    sed -i -e 's/\r$//' "$IOT_LAN_ACTIVE_FILE"
    . "$IOT_LAN_ACTIVE_FILE"
  else
    echo "Warning: Env file not found at $IOT_LAN_ACTIVE_FILE, falling back to auto-detection."
  fi

  WAN_IF="${ETH_LAN:-$(ip route show default | awk '/default/ {print $5}' | head -n1)}"
  echo "Applying NAT / masquerade rules for interface '$WAN_IF'..."

  iptables -t nat -C POSTROUTING -o "$WAN_IF" -j MASQUERADE 2>/dev/null || \
    iptables -t nat -A POSTROUTING -o "$WAN_IF" -j MASQUERADE
  iptables -C FORWARD -i br0 -o "$WAN_IF" -j ACCEPT 2>/dev/null || \
    iptables -A FORWARD -i br0 -o "$WAN_IF" -j ACCEPT
  iptables -C FORWARD -i "$WAN_IF" -o br0 -m state --state RELATED,ESTABLISHED -j ACCEPT 2>/dev/null || \
    iptables -A FORWARD -i "$WAN_IF" -o br0 -m state --state RELATED,ESTABLISHED -j ACCEPT

  echo "Applied NAT / masquerade rules."

  printf "Install iptables-persistent to save these rules across reboot? [y/N]: " >&2
  IFS= read -r install_persistent || true
  case "$install_persistent" in
    y|Y)
      apt install -y iptables-persistent
      netfilter-persistent save
      echo "Saved iptables rules via iptables-persistent."
      ;;
    ""|n|N)
      echo "Skipping iptables-persistent installation."
      ;;
    *)
      echo "Invalid choice '$install_persistent'. Expected y or n." >&2
      exit 1
      ;;
  esac
}

echo "Reloading sysctl settings..."
sysctl --system

if command -v netplan >/dev/null 2>&1; then
  echo "Applying netplan configuration..."
  netplan generate
  netplan apply
else
  echo "Skipping netplan apply: netplan command not found."
fi

restart_service_if_present dnsmasq
WIFI_INTERFACE=$(sed -n 's/^WIFI_INTERFACE="//p' "$IOT_LAN_ACTIVE_FILE" | sed 's/"$//')
case "$(printf '%s' "${WIFI_INTERFACE:-}" | tr '[:upper:]' '[:lower:]')" in
  none|-|n|no|'') echo "WIFI_INTERFACE=none; skipping hostapd restart" ;;
  *) restart_service_if_present hostapd ;;
esac
restart_service_if_present avahi-daemon

printf "Apply NAT / masquerade iptables rules now? [y/N]: " >&2
IFS= read -r apply_nat || true
case "$apply_nat" in
  y|Y)
    apply_nat_rules
    ;;
  ""|n|N)
    echo "Skipping NAT / masquerade rule setup."
    ;;
  *)
    echo "Invalid choice '$apply_nat'. Expected y or n." >&2
    exit 1
    ;;
esac

echo "Setting up periodic DHCP lease export for Homepage..."
OUTPUT_DIR="/srv/docker/assets"
mkdir -p "$OUTPUT_DIR"

# Use absolute path based on the repository structure
EXPORT_SCRIPT="/srv/nexus-os/scripts/networking/export_dhcp_leases.sh"

CRON_FILE="/etc/cron.d/export_dhcp_leases"

if [ -f "$EXPORT_SCRIPT" ]; then
  chmod +x "$EXPORT_SCRIPT"
  sh "$EXPORT_SCRIPT"

  # Ensure cron package is installed
  if ! dpkg -l | grep -qE '^ii\s+cron'; then
    echo "Installing cron service..."
    apt-get update && apt-get install -y cron
  fi

  # Write directly to /etc/cron.d specifying the 'root' user context
  echo "* * * * * root sh $EXPORT_SCRIPT >/dev/null 2>&1" > "$CRON_FILE"
  chmod 644 "$CRON_FILE"
  systemctl enable --now cron
  echo "  cron job installed in $CRON_FILE"
else
  echo "  skipping: export_dhcp_leases.sh not found at $EXPORT_SCRIPT"
fi

echo "Step 7 complete: applied configuration activated. A reboot is recommended, especially after network changes."
