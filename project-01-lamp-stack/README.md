# Project 1: LAMP Stack Deployment Automation with Ansible

## Project Description

This project demonstrates fully automated deployment of a LAMP stack (`Linux`, `Apache`, `MariaDB`, `PHP`) on RHEL-compatible hosts using Ansible. The scenario reflects a common systems administration task: repeatable provisioning of a PHP-based web environment with a dedicated database tier.

## Project Goal

Automate deployment of a complete LAMP environment across two servers:

- **Web Server**: Apache + PHP + **3 hosted websites** via VirtualHosts
- **Database Server**: MariaDB with **2 application databases**

### Hosted Websites

| Website | Domain | Description | Database |
|---------|--------|-------------|----------|
| **Company** | `company.lab.local` | Corporate site, static + PHP | No |
| **Blog** | `blog.lab.local` | Dynamic company blog | `blog_db` |
| **Shop** | `shop.lab.local` | E-commerce storefront | `shop_db` |

## Business Scenario

> The company needs a fast, repeatable deployment for three web applications: a corporate website, a company blog, and an online store. The solution must separate the web and database tiers, configure VirtualHosts, and provision dedicated databases for the dynamic applications. The deployment must be reproducible and documented.

---

## Learning Value

### What You Will Learn

| Area | Skills |
|------|--------|
| **Ansible Basics** | Playbooks, roles, handlers, variables, templates |
| **Ansible Roles** | Modular, reusable role design |
| **Jinja2** | Dynamic configuration templating |
| **Ansible Vault** | Secure secret management |
| **Apache** | Installation, VirtualHosts, PHP-FPM integration |
| **MariaDB** | Installation, hardening, database and user provisioning |
| **PHP** | Module installation, `php.ini`, PHP-FPM |
| **SELinux** | Booleans and context management for Apache |
| **firewalld** | Service and port exposure control |
| **Networking** | Inter-host application connectivity |

---

## Architecture

```text
┌─────────────────────────────────────────────────────────────────────────┐
│                              Client Access                              │
│                                                                         │
│  company.lab.local     blog.lab.local       shop.lab.local              │
│         │                    │                    │                     │
└─────────┼────────────────────┼────────────────────┼─────────────────────┘
          │                    │                    │
          └────────────────────┼────────────────────┘
                               ▼
┌─────────────────────────────────────────────────────────────────────────┐
│                        Web Server (node1)                               │
│                          10.28.0.201                                    │
│                                                                         │
│  Apache + PHP-FPM                                                       │
│  ├── company -> /var/www/company                                        │
│  ├── blog    -> /var/www/blog     -> blog_db                            │
│  └── shop    -> /var/www/shop     -> shop_db                            │
└──────────────────────────────────┬──────────────────────────────────────┘
                                   │
                                   │ TCP/3306
                                   ▼
┌─────────────────────────────────────────────────────────────────────────┐
│                      Database Server (node2)                            │
│                          10.28.0.202                                    │
│                                                                         │
│  MariaDB                                                                │
│  ├── blog_db  (blog_user)                                               │
│  └── shop_db  (shop_user)                                               │
└─────────────────────────────────────────────────────────────────────────┘
```

---

## Project Structure

```text
project-01-lamp-stack/
├── README.md
├── ansible/
│   ├── ansible.cfg
│   ├── inventory/
│   │   ├── hosts.yml
│   │   └── group_vars/
│   │       ├── all.yml
│   │       ├── webservers.yml
│   │       └── dbservers.yml
│   ├── playbooks/
│   │   ├── site.yml
│   │   ├── webservers.yml
│   │   └── dbservers.yml
│   ├── roles/
│   │   ├── common/
│   │   ├── apache/
│   │   ├── php/
│   │   └── mariadb/
│   └── vault/
│       ├── secrets.yml
│       └── README.md
└── docs/
    ├── setup-guide.md
    └── troubleshooting.md
```

---

## Deployment Instructions

### Prerequisites

1. **Project 0 infrastructure** is running
2. **control** (`10.28.0.200`) is available with Ansible installed
3. **node1** (`10.28.0.201`) is available as the web server
4. **node2** (`10.28.0.202`) is available as the database server
5. SSH connectivity is already configured by Project 0

### Step 1: Copy the Project to the Control Node

**Option A - recommended: enter the control node through Vagrant**

```powershell
cd project-00-infrastructure/vagrant
vagrant ssh control
```

Then switch to the `ansible` user:

```bash
sudo su - ansible
git clone <repo-url>
cd <repo-name>/project-01-lamp-stack/ansible
```

**Option B - direct copy from Windows**

```powershell
scp -r project-01-lamp-stack ansible@10.28.0.200:~/
```

### Step 2: Verify Ansible Collections

The required collections should already be installed during control-node provisioning:

```bash
ansible-galaxy collection list | grep -E "(ansible.posix|community.general|community.mysql)"
```

Expected output:

```text
ansible.posix        2.1.0
community.general    12.4.0
community.mysql      4.1.0
```

If any collection is missing:

```bash
ansible-galaxy collection install ansible.posix community.general community.mysql
```

### Step 3: Configure Vault

`ansible.cfg` already contains `vault_password_file = ~/.vault_pass`.

```bash
cd ~/project-01-lamp-stack/ansible

echo "YourStrongVaultPassword123!" > ~/.vault_pass
chmod 600 ~/.vault_pass

# Fix permissions if the project was copied with SCP
chmod u+w vault/

# Encrypt the secrets file
ansible-vault encrypt vault/secrets.yml

# Optional secret management
ansible-vault edit vault/secrets.yml
ansible-vault decrypt vault/secrets.yml
```

### Step 4: Validate the Inventory

```bash
ansible-inventory --list
```

### Step 5: Validate Connectivity

```bash
ansible all -m ping
```

Expected result:

```text
node1 | SUCCESS => { "ping": "pong" }
node2 | SUCCESS => { "ping": "pong" }
```

### Step 6: Run the Playbook

#### Option A: Full Deployment

```bash
# Dry run
ansible-playbook playbooks/site.yml --check --diff

# Full deployment
ansible-playbook playbooks/site.yml
```

#### Option B: Deploy by Host Group

```bash
# Database first
ansible-playbook playbooks/dbservers.yml

# Then web tier
ansible-playbook playbooks/webservers.yml
```

> The order matters. The web tier depends on a working database tier.

#### Option C: Deploy Selected Components with Tags

```bash
ansible-playbook playbooks/site.yml --tags "apache"
ansible-playbook playbooks/site.yml --tags "mariadb"
ansible-playbook playbooks/site.yml --tags "php"
```

---

## Deployment Verification

### Step 1: Configure Local Name Resolution on Windows

Add the following entries to `C:\Windows\System32\drivers\etc\hosts`:

```text
10.28.0.201 company.lab.local www.company.lab.local
10.28.0.201 blog.lab.local www.blog.lab.local
10.28.0.201 shop.lab.local www.shop.lab.local
```

### Step 2: Validate from the Control Node with `curl`

```bash
# Company
curl -H "Host: company.lab.local" http://10.28.0.201/
curl -H "Host: company.lab.local" http://10.28.0.201/info.php

# Blog
curl -H "Host: blog.lab.local" http://10.28.0.201/
curl -H "Host: blog.lab.local" http://10.28.0.201/db-test.php

# Shop
curl -H "Host: shop.lab.local" http://10.28.0.201/
curl -H "Host: shop.lab.local" http://10.28.0.201/db-test.php
```

### Step 3: Validate from a Browser

| Site | URL | Expected Result |
|------|-----|-----------------|
| Company | `http://company.lab.local/` | Corporate landing page |
| Blog | `http://blog.lab.local/` | Blog site |
| Shop | `http://shop.lab.local/` | Storefront |

Additional checks:

- `http://company.lab.local/info.php` -> PHP Info
- `http://blog.lab.local/db-test.php` -> database connectivity to `blog_db`
- `http://shop.lab.local/db-test.php` -> database connectivity to `shop_db`

### Service Verification

```bash
# Web server
ssh ansible@10.28.0.201
sudo systemctl status httpd
sudo systemctl status php-fpm

# Database server
ssh ansible@10.28.0.202
sudo systemctl status mariadb
```

### Database Connectivity Tests

```bash
# node1 is the only host allowed to connect to MariaDB remotely
ssh ansible@10.28.0.201

mysql -h 10.28.0.202 -u blog_user -p blog_db
mysql -h 10.28.0.202 -u shop_user -p shop_db
```

> Direct database access from the control node is intentionally blocked by the firewall. Only the web server can connect to the database tier.

---

## Success Criteria

### Functional

- [ ] Apache serves content on port `80`
- [ ] PHP is configured correctly and `phpinfo()` works
- [ ] PHP-FPM handles PHP requests successfully
- [ ] MariaDB accepts connections from the web tier
- [ ] All **3 VirtualHosts** work correctly
- [ ] `db-test.php` connects to the expected databases

### Security

- [ ] SELinux runs in enforcing mode on both hosts
- [ ] `firewalld` exposes only required services and ports
- [ ] MariaDB accepts connections only from approved hosts
- [ ] Passwords are stored in an encrypted vault

### Verification Commands

```bash
ssh ansible@10.28.0.201 "getenforce"
ssh ansible@10.28.0.202 "getenforce"

ssh ansible@10.28.0.201 "sudo firewall-cmd --list-all"
ssh ansible@10.28.0.202 "sudo firewall-cmd --list-all"

ansible-playbook playbooks/site.yml
```

The final playbook run should ideally converge with `changed=0`.

---

## Additional Information

See:

- `docs/setup-guide.md` for the full setup walkthrough
- `docs/troubleshooting.md` for troubleshooting guidance

---

## Reference Documentation

- [Ansible Documentation](https://docs.ansible.com/)
- [Apache HTTP Server Documentation](https://httpd.apache.org/docs/)
- [MariaDB Documentation](https://mariadb.com/kb/en/)
- [AlmaLinux Documentation](https://wiki.almalinux.org/)
