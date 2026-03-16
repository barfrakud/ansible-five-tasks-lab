# Architektura

## Topologia sieci

```
┌─────────────────────────────────────────────────────────────────────────┐
│                    Bridged Network: 10.28.0.0/24                        │
│                                                                         │
│  ┌──────────────┐                                                       │
│  │   control    │  Ansible Control Node                                 │
│  │ 10.28.0.200  │  Zarządza node1-5                                     │
│  └──────┬───────┘                                                       │
│         │ SSH                                                           │
│  ┌──────┼──────────────────────────────────────────────────────────┐    │
│  │      ▼              ▼              ▼              ▼             │    │
│  │ ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌──────────┐        │    │
│  │ │  node1   │  │  node2   │  │  node3   │  │  node4   │        │    │
│  │ │  Web     │  │  DB      │  │ Monitor  │  │  Backup  │        │    │
│  │ │ .201     │  │ .202     │  │ .203     │  │ .204     │        │    │
│  │ └──────────┘  └──────────┘  └──────────┘  └──────────┘        │    │
│  │                    PRODUCTION ZONE                              │    │
│  └────────────────────────┬───────────────────────────────────────┘    │
│                           │ Logi (Promtail → Loki)                     │
│                           ▼                                             │
│                    ┌──────────┐                                         │
│                    │  node5   │  Security Operations Center             │
│                    │ Security │  Loki SIEM, OpenSCAP, Grafana           │
│                    │ .205     │                                         │
│                    └──────────┘                                         │
│                    SECURITY ZONE                                        │
└─────────────────────────────────────────────────────────────────────────┘
```

## Komponenty per serwer

### control — Ansible Control Node
- Ansible 2.20 (Python 3.12 on control node)
- Zarządza node1-5 przez SSH
- Vagrant + VirtualBox (provisioning)

### node1 — Web Server (Projekt 01+)
- Apache + PHP-FPM
- 3 strony: company.lab.local, blog.lab.local, shop.lab.local
- Node Exporter (9100), Apache Exporter (9117) → Prometheus
- Promtail agent → Loki
- Hardening: firewalld (HTTP/HTTPS), auditd, AIDE, fail2ban

### node2 — Database Server (Projekt 01+)
- MariaDB (blog_db, shop_db)
- Node Exporter (9100), MySQL Exporter (9104) → Prometheus
- Firewall: MariaDB (3306) tylko z node1
- Backup: local-db-backup.sh (mysqldump + gzip)
- Hardening: auditd, AIDE, fail2ban

### node3 — Monitoring Server (Projekt 02+)
- Prometheus (9090) — scraping metryk
- Grafana (3000) — dashboardy z provisioning
- Alertmanager (9093) — routing alertów
- Blackbox Exporter (9115) — HTTP probe 3 stron
- Mailhog (8025) — przechwytywanie emaili alertów
- Node Exporter (9100) — metryki własne

### node4 — Backup Server (Projekt 03+)
- Użytkownik `backup` z kluczem SSH ED25519
- rsync incremental z --link-dest (hardlinki)
- GFS rotation: daily (7d), weekly (4w), monthly (12m)
- Skrypty: backup-files.sh, backup-verify.sh, restore-files.sh, restore-database.sh
- 6 cron jobów (backup, cleanup, weryfikacja, raport)

### node5 — Security Server (Projekt 05)
- Loki SIEM (3100) — agregacja logów z node1-4
- Grafana Security (3000) — dashboardy bezpieczeństwa
- OpenSCAP / Lynis — raporty compliance

## Model bezpieczeństwa (Defense in Depth)

| Warstwa | Narzędzia |
|---------|-----------|
| Sieć | firewalld z rich rules per serwer |
| System | Kernel hardening (sysctl), SELinux enforcing |
| Dostęp | SSH key-only, sudo RBAC, PAM (faillock, pwquality) |
| Audyt | auditd, AIDE (file integrity) |
| Detekcja | fail2ban, centralne logi (Loki) |
| Compliance | OpenSCAP (CIS Benchmark), Lynis |
