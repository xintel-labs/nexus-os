#!/bin/sh
set -eu
# NEXUS framework: install the edge bundle and run it as a persistent systemd
# service with the dashboard reachable on the LAN.
#
# NEXUS ships as a self-contained, air-gapped release bundle
# (`nexus-edge-<version>-<arch>.tar.zst`, optionally a self-extracting `.run`).
# This script:
#   1. unpacks the bundle into /srv/nexus/<bundle-dir>/ and points the stable
#      /srv/nexus/current symlink at it (an upgrade just re-points the symlink);
#   2. writes /etc/nexus/nexus.env with NEXUS_WEB_BIND=all so the dashboard is
#      reachable on the LAN — the daemon binds loopback only by default
#      (ADR-034 / AGENTS.md "bind localhost only in Phase 1");
#   3. installs and enables a systemd unit that runs /srv/nexus/current.
#
# Usage:
#   sh n1_install_nexus.sh [path/to/nexus-edge-<version>-<arch>.tar.zst]
#
# With no argument it looks for a bundle beside this script, in /srv/nexus-os,
# or in /srv/nexus. Releases are published at
# https://github.com/xintel-labs/nexus-os/releases (tag `nexus-edge-<version>`);
# pass the downloaded bundle path explicitly. If a release is already unpacked
# under /srv/nexus/nexus-edge-* and no bundle is given, that release is used.
#
# On first install the seeded demo DB is stamped with the deployment's
# credentials and server identity (override via env vars):
#   NEXUS_ADMIN_PASSWORD     (default: admin)
#   NEXUS_OPERATOR_PASSWORD  (default: operator)
#   NEXUS_DEMO_PASSWORD      (default: nexomation)
#   NEXUS_SERVER_NAME        (default: NEXUS Demo)
#   NEXUS_ICON_COLOR         (default: #FFFFFF)
#   NEXUS_RESEED             (default: 0) 1 = replace an existing DB with the
#                            bundled demo state (the old DB is backed up first).
#
# A stale demo DB (one with no EMS domains while the bundle ships some) is
# detected and re-seeded automatically, because keeping it would leave the
# EMS/SCADA menus empty.

case "${0##*/}" in
  sh|dash|bash)
    echo "Error: do not source this script. Run it with 'sh n1_install_nexus.sh' or './n1_install_nexus.sh'." >&2
    return 1 2>/dev/null || exit 1
    ;;
esac

REPO_ROOT="/srv/nexus-os"
NEXUS_ROOT="/srv/nexus"
NEXUS_DATA_DIR="$NEXUS_ROOT/data"
CURRENT_LINK="$NEXUS_ROOT/current"
ENV_DIR="/etc/nexus"
ENV_FILE="$ENV_DIR/nexus.env"
UNIT_FILE="/etc/systemd/system/nexus.service"
WEB_PORT="${NEXUS_WEB_PORT:-8080}"
# Dedicated unprivileged service user (never run the daemon as root).
NEXUS_USER="nexus"

# Progress goes to stderr so functions that return a value (the bundle path) can
# keep stdout clean for `$(...)` capture.
log() { printf '%s\n' "$*" >&2; }
die() { printf 'Error: %s\n' "$*" >&2; exit 1; }

require_root() {
  [ "$(id -u)" -eq 0 ] || die "run as root (sudo sh $0)"
}

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || die "required command '$1' not found (install it first)"
}

# Create the dedicated system user that runs the daemon. No login shell and no
# home of its own: all state lives under NEXUS_DATA_DIR.
ensure_user() {
  if id "$NEXUS_USER" >/dev/null 2>&1; then
    log "User $NEXUS_USER already exists"
  else
    log "Creating system user $NEXUS_USER"
    useradd --system --no-create-home --home-dir "$NEXUS_DATA_DIR" \
      --shell /usr/sbin/nologin --comment "NEXUS edge daemon" "$NEXUS_USER"
  fi
}

# Locate the release bundle: explicit argument, else the newest
# nexus-edge-*.tar.zst beside this script / in the repo / in /srv/nexus.
# Prints the path on stdout; returns non-zero if none is found.
find_bundle() {
  if [ "$#" -ge 1 ] && [ -n "$1" ]; then
    [ -f "$1" ] || die "bundle not found: $1"
    printf '%s\n' "$1"
    return 0
  fi
  for dir in "$(dirname "$0")" "$REPO_ROOT" "$NEXUS_ROOT"; do
    candidate="$(ls -1t "$dir"/nexus-edge-*.tar.zst 2>/dev/null | head -n1 || true)"
    if [ -n "$candidate" ]; then
      printf '%s\n' "$candidate"
      return 0
    fi
  done
  return 1
}

# Newest already-unpacked release directory under /srv/nexus, if any. The
# trailing `/` in the glob restricts the match to directories, so a stray
# nexus-edge-*.tar.zst file is never mistaken for an unpacked release.
find_existing_release() {
  ls -1dt "$NEXUS_ROOT"/nexus-edge-*/ 2>/dev/null | head -n1 | sed 's:/$::' || true
}

# Extract the `git <sha>` field from `nexus-core --version` output.
installed_git_sha() {
  "$1" --version 2>/dev/null | sed -n 's/.*git \([0-9a-f]\{7,\}\).*/\1/p' | head -n1
}

# Extract the `git_sha` field from the bundle's manifest.json without unpacking
# (decompress the tarball and pull just that file to stdout; no jq).
bundle_git_sha() {
  zstd -dc "$1" 2>/dev/null | tar -xO -f - manifest.json 2>/dev/null | \
    sed -n 's/.*"git_sha"[[:space:]]*:[[:space:]]*"\([0-9a-f]\{7,\}\)".*/\1/p' | head -n1
}

# Unpack the bundle into /srv/nexus/<bundle-dir> and print that directory.
#
# The version in the bundle name stays `0.1.0` during development, so a re-install
# of a *newer* build lands in the same directory as the previous one. We compare
# the bundle's git SHA (from manifest.json) with the installed binary's
# (`nexus-core --version`) and re-unpack when they differ — otherwise a
# same-version re-install would silently keep the old binary.
unpack_bundle() {
  bundle="$1"
  case "$bundle" in
    *.tar.zst)
      base="$(basename "$bundle" .tar.zst)"
      dest="$NEXUS_ROOT/$base"
      if [ -x "$dest/bin/nexus-core" ]; then
        want="$(bundle_git_sha "$bundle")"
        have="$(installed_git_sha "$dest/bin/nexus-core")"
        if [ -n "$want" ] && [ "$want" = "$have" ]; then
          log "Release already unpacked at $dest (git $have)"
          printf '%s\n' "$dest"
          return 0
        fi
        log "Re-unpacking $bundle -> $dest (installed git ${have:-unknown}, bundle git ${want:-unknown})"
        rm -rf "$dest"
      fi
      log "Unpacking $bundle -> $dest"
      mkdir -p "$dest"
      # The tarball holds bin/, assets/, dsl/, ... at its top level, so extract
      # straight into the release dir.
      zstd -dc "$bundle" | tar -xf - -C "$dest"
      ;;
    *.run)
      base="$(basename "$bundle" .run)"
      dest="$NEXUS_ROOT/$base"
      if [ -x "$dest/bin/nexus-core" ]; then
        log "Re-unpacking $bundle -> $dest"
        rm -rf "$dest"
      fi
      log "Running self-extracting installer $bundle in $NEXUS_ROOT"
      ( cd "$NEXUS_ROOT" && sh "$bundle" )
      ;;
    *)
      die "unsupported bundle type: $bundle (expected .tar.zst or .run)"
      ;;
  esac
  [ -x "$dest/bin/nexus-core" ] || die "unpacked release is missing bin/nexus-core: $dest"
  printf '%s\n' "$dest"
}

# Write /etc/nexus/nexus.env, preserving an existing file but guaranteeing the
# LAN-bind key is present.
write_env_file() {
  mkdir -p "$ENV_DIR"
  if [ -f "$ENV_FILE" ]; then
    log "Keeping existing $ENV_FILE"
    if ! grep -q '^NEXUS_WEB_BIND=' "$ENV_FILE"; then
      printf 'NEXUS_WEB_BIND=all\n' >> "$ENV_FILE"
      log "Added NEXUS_WEB_BIND=all to $ENV_FILE"
    fi
  else
    log "Writing $ENV_FILE"
    cat > "$ENV_FILE" <<EOF
# NEXUS edge daemon environment (read by nexus.service, ADR-034).
NEXUS_DATA_DIR=$NEXUS_DATA_DIR
NEXUS_WEB_PORT=$WEB_PORT
# Expose the dashboard on the LAN. The daemon binds loopback only by default;
# `all` binds [IP_ADDRESS] + [IP_ADDRESS]. There is no auth yet (ADR-040), so only
# do this on a trusted network.
NEXUS_WEB_BIND=all
EOF
  fi
  chmod 0644 "$ENV_FILE"
}

# Install a systemd unit adapted to the /srv/nexus layout. Deliberately NOT the
# stock packaging/nexus.service: that one targets /opt/nexus + /var/lib/nexus and
# uses ProtectSystem=strict, which would block the daemon writing its site tree
# (dsl/, nexus-features.json) inside the release dir.
write_unit() {
  log "Writing $UNIT_FILE"
  cat > "$UNIT_FILE" <<EOF
[Unit]
Description=NEXUS edge daemon (Matter accessory + EMS dashboard)
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
# Run unprivileged as the dedicated service user (never root). The daemon binds
# only non-privileged ports (8080/5540) and writes only under the data dir + the
# release tree, so it never needs root.
User=$NEXUS_USER
Group=$NEXUS_USER
ExecStart=$CURRENT_LINK/bin/nexus-core run-merged
WorkingDirectory=$CURRENT_LINK
EnvironmentFile=-$ENV_FILE
Restart=on-failure
RestartSec=5s

[Install]
WantedBy=multi-user.target
EOF
  chmod 0644 "$UNIT_FILE"
}

# Stop any manually-started daemon so the service can bind the port.
stop_manual() {
  if [ -x "$NEXUS_ROOT/stop.sh" ]; then
    log "Stopping any manually-started daemon"
    ( cd "$NEXUS_ROOT" && ./stop.sh ) || true
  fi
  pkill -f 'nexus-core run-merged' 2>/dev/null || true
  sleep 1
}

require_root
require_cmd zstd
require_cmd tar
require_cmd systemctl

# 1. Resolve the release: if this installer was shipped inside an unpacked
#    release (it sits beside bin/), use that release directly; otherwise unpack
#    a bundle if given/found, else use an existing unpacked release.
dest=""
script_dir="$(cd "$(dirname "$0")" && pwd)"
if [ -x "$script_dir/bin/nexus-core" ]; then
  dest="$script_dir"
  log "Using the release this installer was shipped in: $dest"
elif bundle="$(find_bundle "$@")"; then
  dest="$(unpack_bundle "$bundle")"
else
  dest="$(find_existing_release)"
  [ -n "$dest" ] || die "no nexus-edge-*.tar.zst found and no unpacked release under $NEXUS_ROOT; pass the bundle path explicitly (download a release from https://github.com/xintel-labs/nexus-os/releases)"
  log "No bundle given; using existing release $dest"
fi

# 2. Point the stable `current` symlink at the release (atomic replace).
ln -sfn "$dest" "$CURRENT_LINK"
log "Linked $CURRENT_LINK -> $dest"

# 3. Service user, state dir, persistent env (LAN bind) + unit.
ensure_user
mkdir -p "$NEXUS_DATA_DIR"
# Count EMS domains in a registry DB via the offline `db info` CLI. Inspects a
# copy so we never mutate the bundle's seeded DB (Registry::open may create
# -wal/-shm sidecars). Prints the number, or nothing if unreadable.
db_ems_domains() {
  tmp="$(mktemp)"
  cp "$1" "$tmp"
  [ -f "$1-wal" ] && cp "$1-wal" "$tmp-wal"
  NEXUS_DB="$tmp" "$2" db info 2>/dev/null | sed -n 's/^ems_domains: //p' | head -n1
  rm -f "$tmp" "$tmp-wal" "$tmp-shm"
}

# Seed the data dir from the release's bundled DB: the bundle ships the current
# demo/simulation state under data/ (ADR-034 §2.4), so a fresh node comes up
# populated instead of empty. Seed when:
#   * there is no DB yet (first install),
#   * NEXUS_RESEED=1 (operator asks for a reset), or
#   * the existing DB is a stale demo DB — it has no EMS domains while the
#     bundle ships some (e.g. a DB created before the EMS domain tables).
# A DB that already has EMS domains is the operator's and is kept.
seeded=0
if [ -f "$dest/data/nexus.db" ]; then
  seed_reason=""
  if [ ! -f "$NEXUS_DATA_DIR/nexus.db" ]; then
    seed_reason="no existing database"
  elif [ "${NEXUS_RESEED:-0}" = "1" ]; then
    seed_reason="NEXUS_RESEED=1"
  else
    existing_ems="$(db_ems_domains "$NEXUS_DATA_DIR/nexus.db" "$dest/bin/nexus-core")"
    bundle_ems="$(db_ems_domains "$dest/data/nexus.db" "$dest/bin/nexus-core")"
    if [ "${existing_ems:-0}" = "0" ] && [ -n "${bundle_ems:-}" ] && [ "$bundle_ems" != "0" ]; then
      seed_reason="existing DB has no EMS domains but the bundle ships $bundle_ems"
    fi
  fi
  if [ -n "$seed_reason" ]; then
    if [ -f "$NEXUS_DATA_DIR/nexus.db" ]; then
      backup="$NEXUS_DATA_DIR/nexus.db.pre-reseed-$(date +%Y%m%d%H%M%S)"
      log "Backing up existing DB to $backup"
      cp -a "$NEXUS_DATA_DIR/nexus.db" "$backup"
    fi
    log "Seeding $NEXUS_DATA_DIR from the bundled demo state ($seed_reason)"
    cp -a "$dest/data/nexus.db" "$NEXUS_DATA_DIR/nexus.db"
    if [ -f "$dest/data/nexus.db-wal" ]; then
      cp -a "$dest/data/nexus.db-wal" "$NEXUS_DATA_DIR/nexus.db-wal"
    fi
    seeded=1
  fi
fi

# Stamp the deployment's credentials and server identity onto the freshly seeded
# demo DB (offline, before the daemon starts). Only on first install — an
# existing DB keeps the operator's own values. Override via env vars.
if [ "$seeded" = "1" ]; then
  NEXUS_BIN="$dest/bin/nexus-core"
  export NEXUS_DB="$NEXUS_DATA_DIR/nexus.db"
  log "Stamping demo credentials and server identity"
  "$NEXUS_BIN" user set-password admin "${NEXUS_ADMIN_PASSWORD:-admin}" \
    || log "warning: could not set admin password"
  "$NEXUS_BIN" user set-password operator "${NEXUS_OPERATOR_PASSWORD:-operator}" \
    || log "warning: could not set operator password"
  "$NEXUS_BIN" user set-password demo "${NEXUS_DEMO_PASSWORD:-nexomation}" \
    || log "warning: could not set demo password"
  "$NEXUS_BIN" settings set server_identity.name "${NEXUS_SERVER_NAME:-NEXUS Demo}" \
    || log "warning: could not set server name"
  "$NEXUS_BIN" settings set server_identity.icon_color "${NEXUS_ICON_COLOR:-#FFFFFF}" \
    || log "warning: could not set icon color"
fi
# Mark the DB as stamped so the launcher's first-run stamp (start_nexus.sh) does
# not overwrite the operator's credentials on a later start. Created even when
# an existing DB was kept, so a manual start never re-stamps it.
if [ -f "$NEXUS_DATA_DIR/nexus.db" ]; then
  touch "$NEXUS_DATA_DIR/.nexus-stamped"
fi
# The daemon writes its site state (dsl/nexnodes, dsl/fbd, dsl/scada,
# nexus-features.json) into the release tree until ADR-034 §3.2 moves it under
# the data dir, so the service user must own both the data dir and the release.
# NOTE: an upgrade stages a new release as root; re-run this script (or chown
# the new release to $NEXUS_USER) so the service can still write site state.
chown -R "$NEXUS_USER:$NEXUS_USER" "$NEXUS_DATA_DIR" "$dest"
write_env_file
write_unit

# Install the polkit rule so the unprivileged daemon can restart its own unit
# (`POST /api/restart-features` -> `systemctl restart nexus.service`). Without it
# polkit refuses the restart with "interactive authentication required".
if [ -f "$dest/packaging/nexus-restart.rules" ]; then
  install -D -m 0644 "$dest/packaging/nexus-restart.rules" \
    /etc/polkit-1/rules.d/50-nexus-restart.rules
  log "Installed polkit rule for restart-features"
fi

# 4. Swap from the manual launcher to the managed service.
stop_manual
systemctl daemon-reload
systemctl enable --now nexus.service

# 5. Report.
sleep 2
log "Service status:"
systemctl --no-pager --full status nexus.service 2>/dev/null | sed -n '1,6p' >&2 || true
if ss -ltn 2>/dev/null | grep -q ":$WEB_PORT "; then
  log "Dashboard listening on port $WEB_PORT (expect [IP_ADDRESS]:$WEB_PORT for LAN access)"
else
  log "Warning: nothing listening on port $WEB_PORT yet; check 'journalctl -u nexus.service -n 50'"
fi

log "Step complete: NEXUS runs as nexus.service (user $NEXUS_USER) with NEXUS_WEB_BIND=all."
log "  env:   $ENV_FILE"
log "  unit:  $UNIT_FILE"
log "  logs:  journalctl -u nexus.service -f"
