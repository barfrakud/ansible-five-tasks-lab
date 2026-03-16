# Project 3: Backup & Disaster Recovery

## Project Description

This project implements a complete backup and disaster recovery strategy for the Linux lab environment. It covers automated file backups, database backups, system configuration backups, integrity verification, and restore-oriented operational procedures aligned with the **3-2-1 backup rule**.

## Project Goal

Build a complete backup and recovery solution:

- **File backups** using `rsync` with retention and rotation
- **Database backups** using `mysqldump` with compression
- **Configuration backups** for `/etc`, scheduled tasks, and package inventory
- **Disaster recovery workflows** and restore automation
- **Backup validation** and execution reporting

## Business Scenario

> The company requires a backup policy aligned with the 3-2-1 principle: 3 copies of data, 2 different media or storage locations, and 1 offsite or isolated copy. Backups must run automatically, be verifiable, and support documented recovery procedures. The assumed objectives are RTO = 4 hours and RPO = 24 hours.

---

## Learning Value

### What You Will Learn

| Area | Skills |
|------|--------|
| **Backup Strategy** | Full, incremental, retention planning, GFS rotation |
| **rsync** | Synchronization, `--delete`, `--link-dest`, SSH transport |
| **Database Backup** | `mysqldump`, compression, scheduled dumps |
| **Compression** | gzip, bzip2, xz usage and trade-offs |
| **Cron** | Automated scheduling |
| **Ansible** | Roles, templates, cron management, handlers |
| **Shell Scripting** | Backup and verification scripts |
| **DR Planning** | RTO, RPO, restore workflows, operational runbooks |

---

## Architecture

```text
┌──────────────────────────────────────────────────────────────────────────────┐
│                         Bridged Network 10.28.0.0/24                        │
│                                                                              │
│  control (10.28.0.200)                                                       │
│  └── Ansible automation                                                      │
│                                                                              │
│  node1 (web)      node2 (db)      node3 (monitoring)      node4 (backup)    │
│  10.28.0.201      10.28.0.202     10.28.0.203             10.28.0.204       │
│                                                                              │
│  backup user on node4 connects via SSH/rsync to node1-node3                 │
│  and stores data under /backup/{daily,weekly,monthly,databases}             │
└──────────────────────────────────────────────────────────────────────────────┘
```

---

## Project Structure

```text
project-03-backup-dr/
├── README.md
├── how-it-works.md
├── ansible/
│   ├── ansible.cfg
│   ├── inventory/
│   ├── playbooks/
│   ├── roles/
│   ├── vault/
│   └── requirements.yml
└── docs/
```

---

## Backup Policy

### Retention Model

The project uses a **Grandfather-Father-Son** approach:

- **daily** backups for short-term retention
- **weekly** backups for medium-term retention
- **monthly** backups for long-term retention

### 3-2-1 Principle

The design is aligned with the 3-2-1 rule:

1. production data on source systems
2. backup copies on the dedicated backup server
3. logically separated backup history through rotation and dedicated storage paths

---

## Deployment Instructions

### Prerequisites

1. **Project 0 infrastructure** is running
2. **Project 1** is deployed so web and database content exists
3. **Project 2** is deployed if you also want to back up monitoring data
4. **node4** is enabled as a dedicated backup server
5. **control** is available with Ansible installed
6. SSH connectivity for the `ansible` user is already configured by Project 0

> This project can be deployed immediately after Project 0, but then only baseline paths such as `/etc` and `/home` will exist. The full business scenario assumes Project 1 and Project 2 are already present.

### Recommended Project Order

```text
Project 0 (infrastructure)
    ├── Project 1 (LAMP Stack)
    ├── Project 2 (Monitoring)
    └── Project 3 (Backup & DR)
```

### Data Covered from Earlier Projects

| Project | Created Assets | Backed Up by Project 3 |
|---------|----------------|------------------------|
| Project 1 | Apache, PHP, MariaDB, 3 websites | `/var/www/company`, `/var/www/blog`, `/var/www/shop`, `blog_db`, `shop_db` |
| Project 2 | Prometheus, Grafana | `/opt/prometheus`, `/var/lib/grafana` |

### Step 0: Enable `node4`

Edit `project-00-infrastructure/vagrant/config.yaml` and set `node4.enabled: true`.

```yaml
- name: node4
  hostname: node4
  ip: "10.28.0.204"
  memory: 2048
  cpus: 1
  role: managed
  description: "Backup Server - rsync, backup storage"
  required_by: "project-03"
  enabled: true
```

Then start the node:

```powershell
cd project-00-infrastructure/vagrant
vagrant up node4
```

### SSH User Model

This project uses **two different SSH users**:

| User | Source | Target | Purpose |
|------|--------|--------|---------|
| `ansible` | control | node1-node4 | configuration management |
| `backup` | node4 | node1-node3 | backup data collection with `rsync` |

The `backup` user keypair is generated on the backup server during deployment and then distributed to the monitored nodes.

### Step 1: Copy the Project to the Control Node

```powershell
cd project-00-infrastructure/vagrant
vagrant ssh control
```

Then:

```bash
sudo su - ansible
git clone <repo-url>
cd <repo-name>/project-03-backup-dr/ansible
```

### Step 2: Configure Vault

```bash
cd ~/project-03-backup-dr/ansible

echo "YourStrongVaultPassword123!" > ~/.vault_pass
chmod 600 ~/.vault_pass

chmod 755 vault/

cp vault/secrets.yml.example vault/secrets.yml
ansible-vault encrypt vault/secrets.yml
```

### Step 3: Install Required Collections

```bash
ansible-galaxy collection install -r requirements.yml
```

Collections used:

- `community.crypto`
- `community.mysql`
- `ansible.posix`

### Step 4: Validate the Inventory

```bash
ansible-inventory --list
ansible all -m ping
```

Expected hosts:

- `node1`
- `node2`
- `node3`
- `node4`

### Step 5: Deploy the Backup Server

This playbook:

- prepares `/backup` storage
- generates the dedicated ED25519 SSH keypair for the `backup` user
- deploys backup, rotation, and verification scripts
- configures cron schedules

```bash
ansible-playbook playbooks/setup-backup-server.yml
```

> This step must run **before** the client playbook, because it generates the SSH key required by the clients.

### Step 6: Deploy Backup Clients and Database Backup

This playbook:

- installs the `backup` user access on `node1`, `node2`, and `node3`
- places the `backup` SSH public key into `authorized_keys`
- deploys pre/post backup hooks
- configures package inventory generation
- creates a MariaDB backup user and local dump workflow on `node2`

```bash
ansible-playbook playbooks/setup-backup-clients.yml
```

> The playbook runs with `serial: 1` to avoid race conditions while fetching the backup-server key.

### Step 7: Trigger the First Backup Manually (Optional)

After steps 5 and 6, the platform is configured but backups will run only according to the cron schedule unless triggered manually.

```bash
ansible-playbook playbooks/run-backup.yml
ansible-playbook playbooks/run-backup.yml -e type=weekly
ansible-playbook playbooks/verify-backup.yml
```

### Alternative: Full Deployment in One Command

```bash
ansible-playbook playbooks/site.yml --check --diff
ansible-playbook playbooks/site.yml
```

---

## Deployment Verification

### Verify from the Control Node

```bash
ansible backup -m shell -a "hostnamectl"
ansible backup -m shell -a "ls -la /backup"
ansible backup -m shell -a "id backup"
ansible backup -m shell -a "crontab -l"
```

### Manual Backup Test

```bash
ssh ansible@10.28.0.204
sudo -iu backup /usr/local/bin/backup-files.sh
sudo ls -R /backup/daily
```

### Database Backup Test

```bash
# On node2
ssh ansible@10.28.0.202
sudo /usr/local/bin/backup-database.sh

# Then validate on node4
ssh ansible@10.28.0.204
sudo ls -lh /backup/databases
```

### Website Backup Verification

```bash
ssh ansible@10.28.0.204
sudo ls -la /backup/daily/node1/var/www/
```

### Automated Verification

```bash
ansible-playbook playbooks/verify-backup.yml
```

### Service and Schedule Verification

```bash
ssh ansible@10.28.0.204
sudo systemctl status crond
crontab -l
```

### SSH Verification from the Backup Server

```bash
ssh ansible@10.28.0.204
sudo -iu backup ssh node1 hostname
sudo -iu backup ssh node2 hostname
sudo -iu backup ssh node3 hostname
```

---

## Success Criteria

### Functional

- [ ] The backup server stores daily, weekly, and monthly backups
- [ ] File backups from application and monitoring servers complete successfully
- [ ] Database dumps are created and collected correctly
- [ ] Backup verification reports pass
- [ ] Cron schedules are installed

### Security

- [ ] Backup access uses a dedicated `backup` user
- [ ] SSH access from `node4` is key-based
- [ ] Database backup uses a minimally privileged MariaDB account

### Code Quality

- [ ] Playbooks are idempotent
- [ ] Backup and verification logs are written consistently

### Useful Verification Commands

```bash
ssh ansible@10.28.0.204 "sudo tree -L 3 /backup"
ssh ansible@10.28.0.204 "sudo tail -n 100 /var/log/backup*.log"
ansible-playbook playbooks/site.yml
ssh ansible@10.28.0.204 "crontab -l"
```

---

## Reference Documentation

- [rsync Documentation](https://download.samba.org/pub/rsync/rsync.html)
- [MariaDB Backup Documentation](https://mariadb.com/kb/en/backup-and-restore-overview/)
- [Ansible Documentation](https://docs.ansible.com/)
- [RHEL Storage Documentation](https://access.redhat.com/documentation/en-us/red_hat_enterprise_linux/)
