# NEXUS-OS setup 1

**Summary**: Choose your setup path, clone the NEXUS-OS repository into `/srv/nexus-os`.

---

## 1. Choose your setup path

If you have a Armbian based board start with [ARMBIAN_SETUP_1](armbian/ARMBIAN_SETUP_1.MD)
For X86/AMD64 boards with Debian or Ubuntu continue here.

## 2. Install git

Before using the NEXUS-OS setup scripts, install `git` manually.
Without `git` you cannot clone the repository.

```bash
sudo apt update
sudo apt install -y git
```

## 3. Clone the repository into `/srv`

```bash
cd /srv
git clone https://github.com/xintel-labs/nexus-os
```

The resulting layout should look like this:

```text
/srv/
├── nexus-os/         <-- Git repository
│   ├── config/       <-- Managed configuration templates and static files
│   ├── docker_source/ <-- Docker stacks and app data sources
│   ├── docs/         <-- Documentation
│   └── scripts/      <-- Setup and deployment scripts
├── active_setup/     <-- Machine-specific active configuration (created later)
└── backup/           <-- Local safety backups (created later)
```

## 6. Choose the next setup path

After the repository exists in `/srv/nexus-os`, continue with either:

- [NEXUS-OS_SETUP_2_MANUAL](NEXUS-OS_SETUP_2_MANUAL.MD)
- [NEXUS-OS_SETUP_2_SCRIPTED](NEXUS-OS_SETUP_2_SCRIPTED.MD)
