# Project 0: Automated Lab Infrastructure Provisioning

## Project Description

This project automates the creation of the lab environment used by all portfolio projects. It uses **Vagrant** with the **Oracle VirtualBox** provider for fast and repeatable provisioning of AlmaLinux 9 virtual machines, which are fully compatible with the RHEL 9 ecosystem.

## Project Goal

Provision a complete lab environment with a single command:

- **Up to 6 AlmaLinux 9 virtual machines** (`control` + `node1`-`node5`)
- **Bridged networking** on `10.28.0.0/24` for LAN access
- A ready-to-use **Ansible control node**
- **SSH keys distributed automatically**
- **Baseline system configuration** including hostname, `/etc/hosts`, and packages
- **Modular node enablement** based on project scope
- **Sequential provisioning** so only required nodes need to be enabled

---

## Learning Value

### What You Will Learn

| Area | Skills |
|------|--------|
| **Vagrant** | `Vagrantfile`, provisioners, multi-machine setups, networking |
| **VirtualBox** | VM customization, snapshots, provider tuning |
| **Shell Provisioning** | Bootstrap scripts, idempotent shell logic |
| **Ansible Basics** | Inventory, `ansible.cfg`, ad-hoc commands |
| **Networking** | Bridged networking, NAT, static IP addressing |
| **Infrastructure as Code** | Versioning, repeatability, documentation |

---

## Lab Architecture

```text
┌────────────────────────────────────────────────────────────────────────────────┐
│                           Windows Host (Oracle VirtualBox 7.x)                │
│                                                                                │
│  ┌──────────────────────────────────────────────────────────────────────────┐  │
│  │                       Bridged Network (local LAN)                       │  │
│  │                            10.28.0.0/24                                 │  │
│  └──────────────────────────────────────────────────────────────────────────┘  │
│       │            │            │            │            │            │       │
│  ┌────▼────┐  ┌────▼────┐  ┌────▼────┐  ┌────▼────┐  ┌────▼────┐  ┌────▼────┐  │
│  │ control │  │  node1  │  │  node2  │  │  node3  │  │  node4  │  │  node5  │  │
│  │10.28.0  │  │10.28.0  │  │10.28.0  │  │10.28.0  │  │10.28.0  │  │10.28.0  │  │
│  │  .200   │  │  .201   │  │  .202   │  │  .203   │  │  .204   │  │  .205   │  │
│  │         │  │         │  │         │  │         │  │         │  │         │  │
│  │ Ansible │  │ Web/App │  │ Database│  │Monitoring│  │ Backup  │  │Security │  │
│  │ Control │  │ Server  │  │ Server  │  │ Server   │  │ Server  │  │ Server  │  │
│  │ 2GB/1C  │  │ 2GB/1C  │  │ 2GB/1C  │  │ 2GB/1C   │  │ 2GB/1C  │  │ 4GB/2C  │  │
│  │ always  │  │ proj-01 │  │ proj-01 │  │ proj-02  │  │ proj-03 │  │ proj-05 │  │
│  │   ON    │  │   ON    │  │   ON    │  │   OFF    │  │   OFF   │  │   OFF   │  │
│  └─────────┘  └─────────┘  └─────────┘  └─────────┘  └─────────┘  └─────────┘  │
│                                        (disabled by default until needed)      │
└────────────────────────────────────────────────────────────────────────────────┘
```

---

## Project Structure

```text
project-00-infrastructure/
├── README.md
└── vagrant/
    ├── Vagrantfile              # Main Vagrant configuration
    ├── config.yaml              # Editable environment parameters
    ├── scripts/
    │   ├── bootstrap-common.sh  # Shared bootstrap for all VMs
    │   ├── bootstrap-control.sh # Control node bootstrap
    │   └── bootstrap-node.sh    # Managed node bootstrap
    ├── files/
    │   └── ansible.cfg          # Base Ansible configuration
    └── ansible/
        └── inventory.ini        # Ansible inventory
```

---

## Quick Start

### Requirements

| Component | Version | Link |
|-----------|---------|------|
| Oracle VirtualBox | 7.x | [Download](https://www.virtualbox.org/wiki/Downloads) |
| Vagrant | 2.4+ | [Download](https://www.vagrantup.com/downloads) |
| RAM | Minimum 8 GB, 16 GB recommended | - |
| Disk | 50 GB of free space | - |

### Provisioning

```powershell
# Enter the Vagrant directory
cd project-00-infrastructure/vagrant

# Start the currently enabled machines
vagrant up
```

### Verification

```bash
# From Windows - basic network check
ping 10.28.0.200

# Preferred access method
vagrant ssh control

# From the control node
cd /home/ansible
ansible all -m ping
```

> Depending on your LAN and host NIC setup, direct `ssh ansible@10.28.0.200` from Windows may or may not work reliably. `vagrant ssh control` is the safest method.

---

## Software Versions

### Python

The control node uses two Python versions:

| Version | Path | Purpose |
|--------|------|---------|
| Python 3.9 | `/usr/bin/python3` | System Python required by AlmaLinux |
| Python 3.12 | `/usr/bin/python3.12` | Dedicated runtime for `ansible-core 2.20` |

```bash
# Check versions
python3 --version
python3.12 --version

# List installed Python binaries
ls /usr/bin/python*
```

### Ansible

| Component | Version | Notes |
|-----------|---------|-------|
| Ansible Core | 2.20.0 | Installed with `pip3.12` |
| Python for Ansible | 3.12 | `/usr/bin/python3.12` |
| Binary path | `/usr/local/bin/ansible` | Available system-wide |

```bash
ansible --version
```


---

## Configuration

### Main Files

| File | Description |
|------|-------------|
| `config.yaml` | Machine definitions, networking, and Ansible user settings |
| `Vagrantfile` | Vagrant provisioning logic |
| `ansible/inventory.ini` | Base inventory |
| `files/ansible.cfg` | Ansible client configuration |

### Customizing the Environment

Edit `config.yaml` to:

- change RAM and CPU allocations
- enable or disable nodes via `enabled: true/false`
- adjust IP addresses
- modify the Ansible user password

### Which Nodes Are Required Per Project?

> You do not need to boot every VM at once. Enable only the nodes required by the current project to conserve host resources.

| Project | Required Nodes | Action in `config.yaml` | Approx. RAM |
|---------|----------------|-------------------------|-------------|
| 01 - LAMP Stack | `control`, `node1`, `node2` | enabled by default | ~6 GB |
| 02 - Monitoring | `control`, `node1`, `node2`, `node3` | set `node3.enabled: true` | ~8 GB |
| 03 - Backup & DR | `control`, `node1`, `node2`, `node3`, `node4` | set `node4.enabled: true` | ~10 GB |
| 04 - Users & SSH | depends on the target estate | enable required nodes | variable |
| 05 - Security | `control`, `node1`-`node5` | set `node5.enabled: true` | ~14 GB |

### Sequential Node Startup

```powershell
# Base environment for Projects 01-02
vagrant up control node1 node2

# Add monitoring for Project 02
vagrant up node3

# Add backup server for Project 03
vagrant up node4

# Add security server for Project 05
vagrant up node5
```

### After Editing `config.yaml`

```powershell
# Reload and reprovision existing machines
vagrant reload --provision

# Or start only the newly enabled machine
vagrant up node4
```

### Resource Profiles

| Profile | Machines | Total RAM | Projects | Notes |
|---------|----------|-----------|----------|-------|
| Minimal | `control + node1 + node2` | ~6 GB | 01 | Base LAMP environment |
| Standard | `+ node3` | ~8 GB | 01-02 | Adds monitoring |
| Extended | `+ node4` | ~10 GB | 01-03 | Adds backup |
| Full | `+ node5` | ~14 GB | 01-05 | Full portfolio lab |

### Machine Specifications

| Machine | Hostname | IP | RAM | CPU | Role | Project Scope |
|---------|----------|----|-----|-----|------|---------------|
| `control` | `control.lab.local` | `10.28.0.200` | 2 GB | 1 | Ansible Control Node | All |
| `node1` | `node1.lab.local` | `10.28.0.201` | 2 GB | 1 | Web/App Server | 01+ |
| `node2` | `node2.lab.local` | `10.28.0.202` | 2 GB | 1 | Database Server | 01+ |
| `node3` | `node3.lab.local` | `10.28.0.203` | 2 GB | 1 | Monitoring Server | 02+ |
| `node4` | `node4.lab.local` | `10.28.0.204` | 2 GB | 1 | Backup Server | 03+ |
| `node5` | `security.lab.local` | `10.28.0.205` | 4 GB | 2 | Security/SOC Server | 05 |

---

## Vagrant Commands

### Basic Commands

```powershell
vagrant up              # Start all enabled machines
vagrant up control      # Start a specific machine
vagrant halt            # Stop machines but keep their state
vagrant destroy -f      # Destroy machines
vagrant status          # Show machine status
vagrant ssh control     # Connect to a VM via SSH
```

### Reprovisioning

```powershell
vagrant provision                 # Run provisioners on all running machines
vagrant provision control         # Reprovision only the control node
vagrant provision node1 node2     # Reprovision selected managed nodes
```

> SSH key distribution is part of the standard provisioning flow. No additional manual SSH bootstrap step is required.

### Provisioning Order

The lab is provisioned in the following order:

```text
1. vagrant up
   ├── control: bootstrap-common -> bootstrap-control -> files -> /etc/hosts
   ├── node1:   bootstrap-common -> bootstrap-node -> /etc/hosts
   └── node2:   bootstrap-common -> bootstrap-node -> /etc/hosts
```

### Snapshots

```powershell
vagrant snapshot save clean-state      # Create a snapshot
vagrant snapshot restore clean-state   # Restore a snapshot
vagrant snapshot list                  # List snapshots
```

---

## Success Criteria

- [ ] `vagrant up` completes without errors
- [ ] Basic connectivity between the VMs works
- [ ] `vagrant ssh control` works
- [ ] `ansible all -m ping` returns `SUCCESS` for all enabled hosts
- [ ] The `ansible` user has passwordless sudo

---

## Reference Documentation

- [Vagrant Documentation](https://www.vagrantup.com/docs)
- [VirtualBox Manual](https://www.virtualbox.org/manual/)
- [AlmaLinux Documentation](https://wiki.almalinux.org/)
- [Vagrant VirtualBox Provider](https://developer.hashicorp.com/vagrant/docs/providers/virtualbox)
