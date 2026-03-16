# Overview — Ansible Five Tasks

## O projekcie

Repozytorium zawiera **6 praktycznych projektów** (projekt 00 + pięć projektów tematycznych), które pokazują umiejętności administracji systemami Linux na poziomie MID z naciskiem na automatyzację Ansible w środowisku RHEL/AlmaLinux.

Projekty budują na sobie — od infrastruktury, przez wdrożenie aplikacji, monitoring, backup, zarządzanie użytkownikami, aż po kompleksowy hardening i SOC.

## Projekty

| # | Projekt | Zakres | Node'y |
|---|---------|--------|--------|
| 00 | Infrastructure Lab | Vagrant + VirtualBox, provisioning, SSH, Ansible setup | control |
| 01 | LAMP Stack | Apache VirtualHosts (3 strony), MariaDB (2 bazy), PHP-FPM, SELinux | node1, node2 |
| 02 | Monitoring Stack | Prometheus, Grafana, Alertmanager, Node/Apache/MySQL/Blackbox Exporter, Mailhog | node3 |
| 03 | Backup & DR | rsync incremental, mysqldump, GFS rotation, restore procedures, cron | node4 |
| 04 | User & SSH Management | 7 użytkowników RBAC, SSH key-only, sudo granularne, PAM (pwquality, faillock) | node1-4 |
| 05 | Security Hardening & SOC | Loki SIEM, Promtail, OpenSCAP, Lynis, kernel hardening, auditd, AIDE, fail2ban | node5 + node1-4 |

## Topologia

```
control (10.28.0.200) ─── Ansible Control Node
    │
    ├── node1 (10.28.0.201) ─── Web Server (Apache, 3 strony WWW)
    ├── node2 (10.28.0.202) ─── Database Server (MariaDB, 2 bazy)
    ├── node3 (10.28.0.203) ─── Monitoring (Prometheus, Grafana)
    ├── node4 (10.28.0.204) ─── Backup Server (rsync, GFS)
    └── node5 (10.28.0.205) ─── Security Server (Loki SIEM, compliance)
```

## Stack technologiczny

- **OS:** AlmaLinux 9 (RHEL 9 compatible)
- **Automatyzacja:** Ansible 2.20, Vagrant 2.4+, VirtualBox 7.x
- **Web:** Apache, PHP-FPM, MariaDB
- **Monitoring:** Prometheus, Grafana, Alertmanager, Node/Apache/MySQL/Blackbox Exporter
- **Backup:** rsync, mysqldump, cron, GFS rotation
- **Security:** SELinux, firewalld, auditd, AIDE, fail2ban, OpenSCAP, Lynis
- **SIEM:** Loki + Promtail
- **Bezpieczeństwo danych:** Ansible Vault (AES-256), SSH key-only auth

## Demonstrowane umiejętności

- **Ansible:** Roles, playbooks, templates (Jinja2), handlers, vault, inventory, group_vars, tags
- **Linux Admin:** SELinux, firewalld, PAM, sudo, cron, systemd, sysctl
- **Networking:** Bridged networking, firewall rich rules, port isolation
- **Security:** CIS Benchmark, NIST SP 800-53, Defense in Depth, RBAC
- **Backup/DR:** Zasada 3-2-1, GFS rotation, RPO/RTO, procedury restore
- **Monitoring:** Pull-based (Prometheus), dashboardy, alerting, PromQL
- **IaC:** Vagrant, multi-machine, provisioning, snapshots
