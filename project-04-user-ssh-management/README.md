# Project 4: Centralized User and SSH Management

## Project Description

This project demonstrates centralized management of Linux users, groups, sudo privileges, and SSH access across multiple RHEL-compatible servers. It models a common enterprise administration task: controlling access consistently, securely, and in an auditable way across heterogeneous server roles.

## Project Goal

Automate user and SSH access management across the infrastructure:

- create and remove users from a central definition
- manage SSH public keys
- implement role-based sudo permissions
- harden SSH configuration
- enforce password policy through PAM

### Managed Servers

| Server | Role | Related Project | Example Users |
|--------|------|-----------------|---------------|
| `node1` | Web server | Project 1 | `sysadmin`, `webmaster`, `content_editor` |
| `node2` | Database server | Project 1 | `sysadmin`, `dba` |
| `node3` | Monitoring | Project 2 | `sysadmin`, `monitoring_admin` |
| `node4` | Backup | Project 3 | `sysadmin`, `backup_operator` |

## Business Scenario

> The company operates multiple services: web applications, monitoring, and backup. Each team requires access only to the servers relevant to its role, with the correct privilege boundaries. Departing employees must lose access immediately. All changes must be repeatable, auditable, and aligned with enterprise access control practices.

---

## Learning Value

### What You Will Learn

| Area | Skills |
|------|--------|
| **User Management** | `useradd`, `usermod`, `userdel`, groups, `/etc/passwd`, `/etc/shadow` |
| **SSH** | `sshd_config`, `authorized_keys`, key-based authentication, SSH hardening |
| **sudo** | `/etc/sudoers`, `sudoers.d`, command restrictions |
| **PAM** | Password policy, lockout controls, authentication flow |
| **Ansible** | Centralized user definitions, loops, conditionals, templates |
| **SELinux** | Label handling for `.ssh` directories and keys |

---

## Architecture

```text
Central definition (users.yml / group_vars)
            │
            ▼
      Ansible control node
            │
            ├── node1 -> web-related access
            ├── node2 -> database-related access
            ├── node3 -> monitoring-related access
            └── node4 -> backup-related access
```

---

## Project Structure

```text
project-04-user-ssh-management/
├── README.md
├── how-it-works.md
├── ansible/
│   ├── ansible.cfg
│   ├── inventory/
│   ├── playbooks/
│   ├── roles/
│   ├── files/
│   │   └── ssh-keys/
│   └── vault/
└── docs/
```

---

## User Definition Model

### System Groups

Typical role groups include:

- `sysadmins`
- `developers`
- `dbadmins`
- `monitoring`
- `backup`

### Users

Typical managed users include:

- `sysadmin`
- `webmaster`
- `dba`
- `monitoring_admin`
- `backup_operator`
- `content_editor`
- `junior_admin`

### Key User Attributes

The project manages:

- login shell
- primary and supplementary groups
- password hash
- SSH public keys
- sudo entitlements
- target host scope
- account removal/offboarding behavior

---

## SSH Hardening Configuration

### Key Security Settings

The project enforces settings such as:

- `PermitRootLogin no`
- `PasswordAuthentication no`
- `PubkeyAuthentication yes`
- `AllowGroups ...`

### Disabled or Restricted Features

- direct root SSH access
- password-based SSH authentication
- unrestricted host access without group-based policy

### Cryptographic Standards

The playbooks are designed around strong modern SSH algorithms and ED25519 user keys.

---

## Deployment Instructions

### Step 1: Prepare User SSH Keys

Generate the keys on the administrator workstation:

```bash
ssh-keygen -t ed25519 -C "sysadmin@lab.local" -f ~/.ssh/sysadmin_key
ssh-keygen -t ed25519 -C "webmaster@lab.local" -f ~/.ssh/webmaster_key
ssh-keygen -t ed25519 -C "dba@lab.local" -f ~/.ssh/dba_key
ssh-keygen -t ed25519 -C "monitoring_admin@lab.local" -f ~/.ssh/monitoring_admin_key
ssh-keygen -t ed25519 -C "backup_operator@lab.local" -f ~/.ssh/backup_operator_key
ssh-keygen -t ed25519 -C "content_editor@lab.local" -f ~/.ssh/content_editor_key
ssh-keygen -t ed25519 -C "junior_admin@lab.local" -f ~/.ssh/junior_admin_key
```

Copy the public keys into the project:

```bash
cp ~/.ssh/sysadmin_key.pub ansible/files/ssh-keys/sysadmin.pub
cp ~/.ssh/webmaster_key.pub ansible/files/ssh-keys/webmaster.pub
# repeat for the remaining users
```

### Step 2: Configure Passwords in Vault

```bash
ansible-vault create ansible/vault/user-passwords.yml
```

Example content:

```yaml
user_passwords:
  sysadmin: "SysAdm1nP@ss2024!"
  webmaster: "WebM@sterP@ss2024!"
  dba: "Db@dm1nP@ss2024!"
  monitoring_admin: "Mon1tor1ngP@ss2024!"
  backup_operator: "B@ckupP@ss2024!"
  content_editor: "C0ntentP@ss2024!"
  junior_admin: "Jun10rP@ss2024!"
```

### Step 3: Run the Playbook

```bash
cd ansible

ansible all -m ping
ansible-playbook playbooks/site.yml --check --diff
ansible-playbook playbooks/site.yml --vault-password-file ~/.vault_pass

ansible-playbook playbooks/users.yml --tags users
ansible-playbook playbooks/ssh-hardening.yml --tags ssh
```

### Step 4: Offboard a User

```bash
ansible-playbook playbooks/remove-users.yml -e "target_user=former_employee"
```

---

## Deployment Verification

### Verify Users

```bash
ansible production -m shell -a "id sysadmin"
ansible webservers -m shell -a "id webmaster"
ansible dbservers -m shell -a "id dba"
ansible monitoring -m shell -a "id monitoring_admin"
ansible backup -m shell -a "id backup_operator"
```

List Ansible-managed users:

```bash
ansible production -m shell -a "awk -F: '\$3 >= 3000 {print \$1, \$3}' /etc/passwd"
```

### Verify SSH Keys

```bash
ansible production -m shell -a "cat /home/sysadmin/.ssh/authorized_keys"
ansible webservers -m shell -a "cat /home/webmaster/.ssh/authorized_keys"
ansible production -m shell -a "ls -la /home/sysadmin/.ssh/"
```

Expected permissions:

- `.ssh` -> `0700`
- `authorized_keys` -> `0600`

### Test SSH Logins

```bash
ssh -i ~/.ssh/sysadmin_key sysadmin@10.28.0.201
ssh -i ~/.ssh/webmaster_key webmaster@10.28.0.201
ssh -i ~/.ssh/dba_key dba@10.28.0.202
ssh -i ~/.ssh/monitoring_admin_key monitoring_admin@10.28.0.203
ssh -i ~/.ssh/backup_operator_key backup_operator@10.28.0.204
```

Negative tests:

```bash
ssh -o PasswordAuthentication=yes sysadmin@10.28.0.201
ssh root@10.28.0.201
```

Both should fail with public-key-only restrictions.

### Verify SSH Configuration

```bash
ansible production -m shell -a "grep -E '^(PermitRootLogin|PasswordAuthentication|PubkeyAuthentication|AllowGroups)' /etc/ssh/sshd_config"
```

### Verify sudo

```bash
ansible production -m shell -a "sudo -l -U sysadmin"
ansible webservers -m shell -a "sudo -l -U webmaster"
ansible dbservers -m shell -a "sudo -l -U dba"
ansible monitoring -m shell -a "sudo -l -U monitoring_admin"
ansible backup -m shell -a "sudo -l -U backup_operator"
ansible webservers -m shell -a "sudo -l -U content_editor"
ansible production -m shell -a "visudo -cf /etc/sudoers"
```

### Verify Password Policy

```bash
ansible production -m shell -a "grep -E '^(minlen|minclass)' /etc/security/pwquality.conf"
ansible production -m shell -a "chage -l sysadmin"
ansible production -m shell -a "grep -E '^(deny|unlock_time)' /etc/security/faillock.conf"
```

### Verify SELinux

```bash
ansible production -m shell -a "getenforce"
ansible production -m shell -a "ls -laZ /home/sysadmin/.ssh/"
```

### Idempotency Check

```bash
ansible-playbook playbooks/site.yml
```

---

## Success Criteria

### Functional

- [ ] Users are created according to the central definition
- [ ] SSH public keys are distributed correctly
- [ ] Users can authenticate with SSH keys
- [ ] sudo rules match assigned responsibilities
- [ ] Role-scoped access works as intended

### Security

- [ ] Password-based SSH login is disabled
- [ ] Root SSH login is disabled
- [ ] PAM password policy is enforced
- [ ] Account lockout is active after repeated failures
- [ ] SELinux remains in enforcing mode

### Offboarding

- [ ] Removed users lose access to all hosts
- [ ] Home directory backup is created before removal
- [ ] Operations are logged to `/var/log/user_management.log`

### Code Quality

- [ ] The playbook is idempotent
- [ ] SSH events are visible in `/var/log/secure`

---

## Key Ansible Modules

| Module | Use Case |
|--------|----------|
| `ansible.builtin.user` | User account lifecycle management |
| `ansible.builtin.group` | Group creation |
| `ansible.posix.authorized_key` | SSH public key distribution |
| `ansible.builtin.template` | `sshd_config`, sudoers generation |
| `ansible.builtin.lineinfile` | PAM and login-policy adjustments |

### Important Techniques

- conditional loops for host-specific user creation
- `password_hash` for `/etc/shadow`-compatible hashes
- `visudo -cf` validation before deploying sudo rules
- `no_log: true` for secret handling

---

## Reference Documentation

- [Ansible User Module](https://docs.ansible.com/ansible/latest/collections/ansible/builtin/user_module.html)
- [OpenSSH Documentation](https://www.openssh.com/manual.html)
- [RHEL Security Hardening Guide](https://access.redhat.com/documentation/en-us/red_hat_enterprise_linux/9/html/security_hardening/)
- [CIS Benchmark for RHEL](https://www.cisecurity.org/benchmark/red_hat_linux)
