# Ansible Five Tasks

## About This Repository

This repository contains **6 hands-on projects** (including Project 0 for lab infrastructure) that demonstrate mid-level Linux Systems Administrator skills, with a strong focus on:

- **Red Hat Enterprise Linux–compatible systems** such as RHEL and AlmaLinux
- **Ansible** for automation and Infrastructure as Code
- **Infrastructure as Code** with Vagrant-based lab provisioning
- **Production-oriented scenarios** modeled after real-world environments

## Portfolio Goal

This portfolio was built to showcase practical Linux systems administration skills in an enterprise-style environment. Each project can be executed inside a VirtualBox lab, with the entire infrastructure automatically provisioned by Project 0.

---

## Project List

| # | Project | Technologies | Difficulty |
|---|---------|--------------|------------|
| **0** | [**Infrastructure Lab**](./project-00-infrastructure/README.md) | **Vagrant, VirtualBox, Shell, IaC** | ⭐⭐ |
| 1 | [LAMP Stack Automation](./project-01-lamp-stack/README.md) | Ansible, Apache, MariaDB, PHP | ⭐⭐⭐ |
| 2 | [Monitoring Stack - Prometheus & Grafana](./project-02-monitoring-stack/README.md) | Prometheus, Grafana, Node Exporter, Alertmanager | ⭐⭐⭐ |
| 3 | [Backup & Disaster Recovery](./project-03-backup-dr/README.md) | rsync, Ansible, cron, LVM snapshots | ⭐⭐⭐ |
| 4 | [Centralized User and SSH Management](./project-04-user-ssh-management/README.md) | Ansible, PAM, SSH, sudo | ⭐⭐⭐⭐ |
| 5 | [Security Hardening & SOC](./project-05-security-hardening/README.md) | SELinux, firewalld, auditd, OpenSCAP, Wazuh | ⭐⭐⭐⭐⭐ |

> **Tip:** Start with **Project 0**. It bootstraps the entire lab environment automatically.

---

## Lab Requirements

| Component | Requirement | Link |
|-----------|-------------|------|
| **RAM** | Minimum 8 GB, 16 GB recommended | - |
| **CPU** | 4+ cores with VT-x/AMD-V enabled | - |
| **Disk** | 50 GB of free space | - |
| **VirtualBox** | 7.x | [Download](https://www.virtualbox.org/wiki/Downloads) |
| **Vagrant** | 2.4+ | [Download](https://www.vagrantup.com/downloads) |

### Lab Network Topology

```text
┌─────────────────────────────────────────────────────────────────┐
│                        VirtualBox Lab                           │
│                   (provisioned by Project 0)                   │
│                                                                 │
│  ┌──────────────┐    ┌──────────────┐    ┌──────────────┐       │
│  │   control    │    │    node1     │    │    node2     │       │
│  │  (Ansible)   │    │  (Web/App)   │    │     (DB)     │       │
│  │ 10.28.0.200  │    │ 10.28.0.201  │    │ 10.28.0.202  │       │
│  └──────────────┘    └──────────────┘    └──────────────┘       │
│                                                                 │
│                    Bridged Network 10.28.0.0/24                 │
└─────────────────────────────────────────────────────────────────┘
```

---

## Quick Start

```powershell
# 1. Install VirtualBox and Vagrant

# 2. Enter the infrastructure directory
cd project-00-infrastructure/vagrant

# 3. Provision the lab
vagrant up

# 4. Connect to the control node
vagrant ssh control

# 5. Validate Ansible connectivity
ansible all -m ping
```

Detailed setup instructions: [Project 0 - Infrastructure Lab](./project-00-infrastructure/README.md)

---

## Skills Demonstrated

### Linux Systems Administration

- RHEL-compatible system installation and configuration
- Package management with `dnf`
- Service management with `systemd`
- Network configuration with NetworkManager and `nmcli`
- Disk and LVM administration

### Ansible and Automation

- Playbook and role authoring
- Ansible Vault for secret management
- Ansible Galaxy collections
- Jinja2 templating
- Handlers and conditional execution
- Inventory design and host grouping

### Security

- SELinux in enforcing mode
- `firewalld`
- SSH hardening
- Auditing with `auditd`
- CIS-style compliance concepts

### Monitoring and Logging

- Prometheus and Grafana
- Node Exporter
- Alertmanager
- Centralized log collection concepts

### Backup and Recovery

- Backup strategy design
- LVM snapshots
- `rsync`
- Disaster recovery procedures

---

## Repository Structure

```text
.
├── README.md
├── project-00-infrastructure/        # Start here
│   ├── README.md
│   └── vagrant/
│       ├── Vagrantfile
│       ├── config.yaml
│       ├── scripts/
│       ├── files/
│       └── ansible/
├── project-01-lamp-stack/
│   ├── README.md
│   ├── ansible/
│   └── docs/
├── project-02-monitoring-stack/
│   ├── README.md
│   ├── ansible/
│   └── docs/
├── project-03-backup-dr/
│   ├── README.md
│   ├── ansible/
│   └── docs/
├── project-04-user-ssh-management/
│   ├── README.md
│   ├── ansible/
│   └── docs/
└── project-05-security-hardening/
    ├── README.md
    ├── ansible/
    └── docs/
```

---

## Author

**barfrakud**

- Email: `barfrakud@gmail.com`

---

## License

MIT License. The projects may be freely used for learning and professional development.
