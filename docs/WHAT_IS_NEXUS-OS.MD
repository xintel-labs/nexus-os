# What is NEXUS-OS?

NEXUS-OS is a decentralised, privacy-focused operating system designed for **XINTEL-DGI nodes** or **Home Hubs** (the **NEXUS-Box**).

> [!NOTE]
> This description of the project aims to inform about what we intend to develop for NEXUS-OS and only partly the current state.

## What is NEXUS-OS?

**NEXUS-OS** is primarily built upon our NEXUS framework, which is an Energy Management System in Rust. NEXUS ships with CONNEX, our decentralised communication layer, which allows inter-node communication and data exchange.

At its core, NEXUS-OS runs on Debian/Armbian and integrates applications through a unique architecture:

- **NEXUS Framework**: The core energy device automation and monitoring happen within NEXUS.

- **CONNEX**: NEXUS's decentralised communication layer, built on Holochain, enabling inter-node communication and data exchange.

- **Holochain**: An open-source framework for building distributed applications (hApps), enabling agent-centric data integrity and peer-to-peer interactions.

- **Unyt**: A multi-tier value/currency and payment rail framework (Holochain based).

## Deployment Profiles

### Home Hub (HEMS)

The **NEXUS-Box** functions as the physical "Brain" of the home, organized into four functional layers:

1. **Physical & Networking**: Establishes secure communication for IOT devices with the integrated LAN router, called NEXUS IOT Router.

2. **Platform & Middleware**: The runtime environment based on Nix and Rust, managing distributed integrity via CONNEX (Holochain) and NEXUS (energy management)

3. **Application Framework**: Utilizes Docker (often on top of Nix) to run containerised AI models and services like a local LLM, which you can use for the NEXUS MCP server.

4. **Intelligence & Analytics**: Enables local execution of Small Language Models (SLMs) (up to 7B parameters, such as DeepSeek or Qwen) for predictive analytics and autonomous behaviour.

**Application Framework (HEMS deployment)**:

The core of the NEXUS-OS Home stack is focused on deploying a managed service for Home Energy Management (HEMS). As an open operating system, it is also capable of running a variety of Smart Home and Home Server applications. We do not intend to launch all such additional products ourselves.

For instance, you can install Home Assistant or Frigate NVR, but keep in mind that these more resource-hungry applications are constrained by available memory.

In short, this comprehensive framework focuses on **enclosed, stable environments** that prioritize user autonomy and connectivity, while allowing the integration of third-party containerized apps and community-driven Holochain applications.

### Core and Sat nodes (XINTEL-DGI)

XINTEL-DGI is our future sovereign, hardware-agnostic, open-source peer-to-peer (P2P) energy management and accounting infrastructure. Rather than treating microgrids or residential home energy management as centralized utility projects, XINTEL-DGI treats every individual household, commercial building, or industrial facility as an autonomous microgrid node.
