#!/bin/sh
set -eu
# Step 1: install the base packages required before configuration backup and deployment.

case "${0##*/}" in
  sh|dash|bash)
    echo "Error: do not source this script. Run it with 'sh s1_init_nexus_os.sh' or './s1_init_nexus_os.sh'." >&2
    return 1 2>/dev/null || exit 1
    ;;
esac

sudo apt update

# Install Cockpit, then add the network manager package.
sudo apt install -y cockpit cockpit-networkmanager

echo "Next step: run s2_init_env_vars.sh"
