# LAMP Stack - Setup Guide

## Prerequisites

### Infrastructure Requirements

Ensure the following VMs from `project-00-infrastructure` are running:

| Server | Hostname | IP Address | Role |
|--------|----------|------------|------|
| Control Node | control | 192.168.56.10 | Ansible Controller |
| Web Server | node1 | 192.168.56.11 | Apache + PHP |
| DB Server | node2 | 192.168.56.12 | MariaDB |

### Verify VMs are Running

```bash
# On Windows host
cd project-00-infrastructure/vagrant
vagrant status
```

Expected output:
```
control                   running (virtualbox)
node1                     running (virtualbox)
node2                     running (virtualbox)
```

---

## Step 1: Copy Project to Control Node

### Option A: Using SCP from Windows

```powershell
# From project root directory
scp -r project-01-lamp-stack ansible@192.168.56.10:~/
```

### Option B: Using Shared Folder (if configured)

```bash
# On control node
cp -r /vagrant/project-01-lamp-stack ~/
```

### Option C: Git Clone (if using repository)

```bash
# On control node
ssh ansible@192.168.56.10
git clone <repo-url>
cd five-projects-rhel-sysadmin-ansible/project-01-lamp-stack
```

---

## Step 2: Configure Ansible Vault

### Create Vault Password File

```bash
# On control node
echo "YourSecureVaultPassword123!" > ~/.vault_pass
chmod 600 ~/.vault_pass
```

### Encrypt Secrets File

```bash
cd ~/project-01-lamp-stack/ansible
ansible-vault encrypt vault/secrets.yml --vault-password-file ~/.vault_pass
```

### Edit Secrets (Optional)

Change default passwords before deployment:

```bash
ansible-vault edit vault/secrets.yml --vault-password-file ~/.vault_pass
```

---

## Step 3: Install Required Ansible Collections

```bash
# On control node
ansible-galaxy collection install ansible.posix
ansible-galaxy collection install community.general
ansible-galaxy collection install community.mysql
```

---

## Step 4: Verify Connectivity

### Test Inventory

```bash
cd ~/project-01-lamp-stack/ansible
ansible-inventory --list
```

### Test SSH Connection

```bash
ansible all -m ping
```

Expected output:
```
node1 | SUCCESS => {
    "ping": "pong"
}
node2 | SUCCESS => {
    "ping": "pong"
}
```

---

## Step 5: Run Deployment

### Dry Run (Check Mode)

```bash
ansible-playbook playbooks/site.yml --check --diff
```

### Full Deployment

```bash
ansible-playbook playbooks/site.yml
```

### Deploy Specific Components

```bash
# Only web servers
ansible-playbook playbooks/webservers.yml

# Only database servers
ansible-playbook playbooks/dbservers.yml

# Only specific tags
ansible-playbook playbooks/site.yml --tags "apache"
ansible-playbook playbooks/site.yml --tags "mariadb"
```

---

## Step 6: Verify Deployment

### Test Web Server

```bash
# From control node
curl http://192.168.56.11/
curl http://192.168.56.11/info.php
curl http://192.168.56.11/db-test.php
```

### Test from Windows Browser

1. Open browser
2. Navigate to: `http://192.168.56.11/`
3. Check PHP Info: `http://192.168.56.11/info.php`
4. Test DB Connection: `http://192.168.56.11/db-test.php`

### Test VirtualHost

Add to Windows hosts file (`C:\Windows\System32\drivers\etc\hosts`):
```
192.168.56.11 webapp.lab.local www.webapp.lab.local
```

Then access: `http://webapp.lab.local/`

### Test Database Connection

```bash
# From control node
mysql -h 192.168.56.12 -u app_user -p webapp_db
# Enter password when prompted
```

---

## Step 7: Post-Deployment Tasks

### Verify Services

```bash
# On node1 (web server)
ssh ansible@192.168.56.11
sudo systemctl status httpd
sudo systemctl status php-fpm

# On node2 (database server)
ssh ansible@192.168.56.12
sudo systemctl status mariadb
```

### Check Firewall Rules

```bash
# On node1
sudo firewall-cmd --list-all

# On node2
sudo firewall-cmd --list-all
```

### Verify SELinux

```bash
# On both nodes
getenforce  # Should return "Enforcing"
```

---

## Quick Reference Commands

| Task | Command |
|------|---------|
| Full deployment | `ansible-playbook playbooks/site.yml` |
| Web servers only | `ansible-playbook playbooks/webservers.yml` |
| DB servers only | `ansible-playbook playbooks/dbservers.yml` |
| Check mode | `ansible-playbook playbooks/site.yml --check` |
| Verbose output | `ansible-playbook playbooks/site.yml -vvv` |
| Specific tags | `ansible-playbook playbooks/site.yml --tags "apache,php"` |
| Skip tags | `ansible-playbook playbooks/site.yml --skip-tags "common"` |
| Limit hosts | `ansible-playbook playbooks/site.yml --limit node1` |
