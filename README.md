[![Discord](https://img.shields.io/badge/Discord-NEXUS--OS-5865F2?logo=discord&logoColor=white)](https://discord.gg/Hbxd6vv98v)

# NEXUS-OS

**NEXUS-OS** is a decentralised, privacy-focused operating system designed for **XINTEL-DGI nodes** or **Home Hubs** (the **NEXUS-Box**), primarily built upon our NEXUS framework, which is an Energy Management System in Rust. NEXUS ships with CONNEX (our decentralised communication layer), which allows inter-node communication and data exchange. The architecture is designed to resolve the fundamental tension in networked systems between **coherence** (the ability to align and act as one) and **sovereignty** (the freedom of participants to remain independent).

See the **[NEXUS user guide](https://docs.page/xintel-labs/nexus-docs/)** for product documentation.

The underlying Operating System can be any Debian/Ubuntu or Armbian OS. The apps
either run on the NEXUS framework, or as Docker apps.

Basically NEXUS-OS can be deployed in different "flavors", corresponding to the
different use cases. There are three main use cases or deployment profiles:

## Deployment Profiles

|     | Deployment Profile | Managed Status | Description & Role |
| --- | ------------------ | -------------- | ------------------------------------------------------------- |
| 1st | **NEXUS-Hub Node** *(XINTEL-NEXUS Server)* | Fully Managed | Industrial Mini Server anchoring the wider XINTEL-NEXUS network. |
| 2nd | **NEXUS-Sat Node** *(NEXUS Satellite)* | Fully Managed | Edge nodes deployed as satellites connected upstream to a Core Node. |
| 3rd | **NEXUS-Home** *(HEMS)* | Partially Managed | Residential or SME deployment acting as an independent Home Energy Management System (HEMS), or smart home platform. |

> [!NOTE]
> This project is in an early stage and only basic functionalities are present yet.
> The NEXUS Framework is a Work in Progress and NEXUS-Sat deployments are not yet implemented.
> Nevertheless, it can already be used to run a Homelab focused on Home Energy Management and / or Home Automation or for NEXUS Energy Simulation projects.

**List of potential use cases in the current stage of development:**

- Developers who want to contribute to the project

These use cases relate to using RK3576/3588 boards!

- People who are interested in edge computing on RK3576/3588 boards
- People who want to run [Frigate NVR](docs/apps/FRIGATE_NVR.md), evcc or Home
  Assistant on a powerful ARM CPU with AI capabilities.
- People who want to run the current NEXUS framework prototype on a edge device,
  instead on a Linux Desktop or Notebook computer.


More information about NEXUS-OS: [WHAT IS NEXUS-OS?](docs/WHAT_IS_NEXUS-OS.MD)
and [VISION](docs/VISION.MD).

## What can you get with NEXUS-OS?

- **An IOT LAN**, which means your NEXUS-Box acts as a local Router and you can separate all your Smart Home devices from the rest of your local network.
- An easy to manage Docker stack with a graphical UI (Dockge).
- All the necessary scripts and Docker compose files to install for instance evcc (evcc.io)
- All the necessary scripts and Docker compose files to install several AI models, as LLM, STT, TTS
- A pre-configured Dashboard (Homepage Dashboard) to get easy access to the apps and monitor your NEXUS-Box.
- If your NEXUS-Box has sufficient RAM (16GB) you can also run larger AI models, as the provided DeepSeek 1.7b model.

![Dashboard](_assets/homepage_dashboard.webp)

## Requirements for RK3576/3588 boards

- A RK3588 board with minimal 8 GB RAM.
- Minimum of 64GB of storage on the RK3588 board, eMMC or SSD
- The tools to flash a SD card.

For a more capable NEXUS-Box we recommend to have 16GB RAM and minimal 128 GB of storage.

## Repository Structure

This `nexus-os` repository contains the core components for deploying and managing NEXUS-OS. When cloned to your target system (e.g., `/srv/nexus-os`), it will have the following structure:

```Text
/srv/
├── nexus-os/         <-- Git Repository (Pushed/Pulled from GitHub)
│   ├── config/       <-- Configuration templates (dnsmasq.conf.template, etc.)
│   ├── docker_source/<-- Full Docker stack for Dockge (needs to be copied)
│   ├── docs/         <-- Documentation
│   └── scripts/      <-- Setup and deployment scripts
├── docker/           <-- Machine-specific docker stack (Dockge etc.)
│   ├── dockge/       <-- Dockge app (compose.yaml)
│   ├── docker_repos/ <-- Docker repositories files (eg. rkvoice-stream)
├── active_setup/     <-- Machine-specific config & active .env (NOT in Git)
├── nexus/            <-- If installed with the NEXUS framework
└── backup/           <-- Local system safety backups (NOT in Git)
```

**Explanation**

- `config/`: Configuration templates (e.g., `dnsmasq.conf.template`, etc.).
- `docker_source/`: Full Docker stack definitions and application data intended to be copied to your machine-specific Docker directory.
- `docs/`: Comprehensive documentation and detailed step-by-step guides for installation and setup.
- `scripts/`: Setup and deployment scripts. The current scripted host setup sequence is `s1_init_nexus_os.sh` → `s2_init_env_vars.sh` → `s3_backup_etc_configs.sh` → `networking/s4_deploy_configs.sh` → `networking/s5_apply_configs.sh` → `networking/s6_validate_configs.sh` → `networking/s7_activate_services.sh`. Docker app-data initialization currently begins with `d1_docker_init.sh`. The NEXUS framework itself is installed by `n1_install_nexus.sh` (unpacks the release bundle into `/srv/nexus`, installs `nexus.service`, and persists `NEXUS_WEB_BIND=all` so the dashboard is reachable on the LAN).

## NEXUS framework release

The NEXUS framework is distributed as pre-built, air-gapped release bundles (the source is closed during Alpha/Beta). Download the bundle for your architecture from the release page:

- **Edge server (RK3588, aarch64):** `nexus-edge-<version>-aarch64.tar.zst` + `install_as_service.sh` (or use `scripts/n1_install_nexus.sh`).
- **Linux desktop (x86_64):** `nexus-edge-<version>-x86_64.run` (or the `.tar.zst` + `install.sh`).

Releases: <https://github.com/xintel-labs/nexus-os/releases> (tag `nexus-edge-<version>`).

On an edge node:

```sh
sudo sh scripts/n1_install_nexus.sh /path/to/nexus-edge-<version>-aarch64.tar.zst
```

## Getting Started

To deploy NEXUS-OS on a fresh RK3588-based system, follow the setup guides in the `docs/` folder.

Here's a high-level overview of the main installation phases:

1. **[NEXUS-OS_SETUP_1](docs/NEXUS-OS_SETUP_1.MD)**:

   * Flash and boot Armbian.
   * Optionally move the system to eMMC.
   * Install `git` and clone the repository into `/srv/nexus-os`.

2. **Choose the setup path**:

   * **[MANUAL PATH](docs/NEXUS-OS_SETUP_2_MANUAL.MD)** for manual editing and copying.
   * **[SCRIPTED PATH](docs/NEXUS-OS_SETUP_2_SCRIPTED.MD)** for the tested host setup scripts.


3. **Network Configuration reference**:

   * Additional network explanations and NAT examples are in [NEXUS-OS_SETUP_3 NETWORKING](docs/NEXUS-OS_SETUP_3_NETWORKING.MD).

4. **Docker and dashboard setup**:

   * How to install the full Docker stack.
   * Deployment of Dockge for user-friendly management of containerized applications.
   * Docker source/app-data initialization begins with `scripts/d1_docker_init.sh`.
   * Steps to deploy other services like EVCC, Whisper (CV), and MMS (TTS) using Dockge.
   * **[NEXUS-OS_SETUP_4 DOCKER](docs/NEXUS-OS_SETUP_4_DOCKER.MD)**

## Contributing

We welcome contributions to NEXUS-OS! Please refer to the `CONTRIBUTING.md` file for guidelines on how to contribute, report issues, or suggest enhancements.

## Known Issues

- The scripted host setup flow may not work on all platforms.
- The minimal SETUP flow is not extensively tested and may need some adjustments.
- The Docker container 'yolo-detection' has been removed, due to performance issues.

## License

Unless otherwise stated, this repository is licensed under Apache-2.0.
The NEXUS framework ([Release](https://github.com/xintel-labs/nexus-os/releases)) is licensed as [Functional Source License](https://github.com/xintel-labs/nexus-docs/blob/main/docs/nexus-licensing.mdx), which is a derivative of the Apache-2.0 license and
is not yet open sourced.
Some subdirectories may be licensed differently; see the local LICENSE files.



## Acknowledgments

NEXUS-OS is developed by XINTEL Labs and uses ideas or apps/libraries from:

- Holochain [Github](https://github.com/holochain)
- Unyt [Github](https://github.com/unytco)
- [evcc.io](https://evcc.io/) (Home Energy Management)
