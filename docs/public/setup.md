# Setup — Jak uruchomić projekt

## Wymagania

| Komponent | Wymaganie |
|-----------|-----------|
| RAM | min. 8 GB (zalecane 16 GB) |
| CPU | 4+ rdzenie z VT-x/AMD-V |
| Dysk | 50 GB wolnego miejsca |
| VirtualBox | 7.x |
| Vagrant | 2.4+ |

## Szybki start

```bash
# 1. Klonowanie repozytorium
git clone <repo-url>
cd Ansible-Five-Tasks

# 2. Uruchomienie infrastruktury (Projekt 00)
cd project-00-infrastructure/vagrant
vagrant up

# 3. Połączenie z control node
vagrant ssh control

# 4. Test Ansible
ansible all -m ping
```

## Kolejność uruchamiania projektów

Projekty budują na sobie — uruchamiaj w kolejności:

```
Projekt 00 (infrastruktura) → Projekt 01 (LAMP) → Projekt 02 (monitoring)
→ Projekt 03 (backup) → Projekt 04 (użytkownicy/SSH) → Projekt 05 (security)
```

### Profile zasobów

| Profil | Maszyny | RAM | Projekty |
|--------|---------|-----|----------|
| Minimalny | control + node1 + node2 | ~3.5 GB | 00, 01 |
| Standardowy | + node3 | ~5 GB | + 02 |
| Rozszerzony | + node4 | ~6 GB | + 03, 04 |
| Pełny | + node5 | ~10 GB | + 05 |

### Projekt 00 — Infrastruktura Lab

```bash
cd project-00-infrastructure/vagrant

# Uruchom podstawowe maszyny (control + node1 + node2)
vagrant up control node1 node2

# Weryfikacja
vagrant ssh control
ansible all -m ping
```

### Projekt 01 — LAMP Stack

```bash
cd project-01-lamp-stack/ansible

# Konfiguracja Vault
echo "TwojeSecureHaslo123!" > ~/.vault_pass
chmod 600 ~/.vault_pass
ansible-vault encrypt vault/secrets.yml

# Dry-run
ansible-playbook playbooks/site.yml --check --diff

# Wdrożenie (najpierw DB, potem Web)
ansible-playbook playbooks/site.yml
```

### Projekt 02 — Monitoring Stack

```bash
# Włącz node3 w config.yaml projektu 00, potem:
cd project-00-infrastructure/vagrant
vagrant up node3

cd ../../project-02-monitoring-stack/ansible

# Vault + wdrożenie
cp vault/secrets.yml.example vault/secrets.yml
ansible-vault encrypt vault/secrets.yml
ansible-playbook playbooks/site.yml
```

### Projekt 03 — Backup & Disaster Recovery

```bash
# Włącz node4 w config.yaml projektu 00, potem:
cd project-00-infrastructure/vagrant
vagrant up node4

cd ../../project-03-backup-dr/ansible

# Vault
cp vault/secrets.yml.example vault/secrets.yml
ansible-vault encrypt vault/secrets.yml

# WAŻNE: kolejność ma znaczenie!
# 1. Backup server (generuje klucz SSH)
ansible-playbook playbooks/setup-backup-server.yml

# 2. Klienci (pobierają klucz z backup servera)
ansible-playbook playbooks/setup-backup-clients.yml

# 3. Opcjonalnie: ręczny backup
ansible-playbook playbooks/run-backup.yml
ansible-playbook playbooks/verify-backup.yml
```

### Projekt 04 — User & SSH Management

```bash
cd project-04-user-ssh-management/ansible

# 1. Wygeneruj klucze SSH (zamień placeholdery w files/ssh-keys/)
ssh-keygen -t ed25519 -C "sysadmin@lab.local" -f /tmp/sysadmin_key
cp /tmp/sysadmin_key.pub files/ssh-keys/sysadmin.pub
# ... powtórz dla pozostałych użytkowników

# 2. Zaszyfruj plik z hasłami
ansible-vault encrypt vault/user-passwords.yml

# 3. Dry-run
ansible-playbook playbooks/site.yml --check --diff

# 4. Wdrożenie
ansible-playbook playbooks/site.yml
```

### Projekt 05 — Security Hardening & SOC

```bash
# Włącz node5 w config.yaml projektu 00, potem:
cd project-00-infrastructure/vagrant
vagrant up node5

cd ../../project-05-security-hardening/ansible

# Faza 0: Security Server
ansible-playbook playbooks/00-security-server-provision.yml
ansible-playbook playbooks/01-loki-install.yml

# Faza 1: Agenty
ansible-playbook playbooks/10-promtail-agents.yml

# Faza 2: Compliance (baseline scan)
ansible-playbook playbooks/20-openscap-install.yml
ansible-playbook playbooks/21-openscap-scan.yml
ansible-playbook playbooks/22-lynis-install.yml
ansible-playbook playbooks/23-lynis-audit.yml

# Faza 3: Hardening (etapowo, testuj po jednym!)
ansible-playbook playbooks/30-kernel-hardening.yml
ansible-playbook playbooks/32-firewall.yml -l node1  # per node!
ansible-playbook playbooks/33-ssh-hardening.yml

# Faza 4: Detection
ansible-playbook playbooks/40-auditd.yml
ansible-playbook playbooks/41-aide.yml
ansible-playbook playbooks/42-fail2ban.yml

# Faza 5: Compliance po hardening (porównanie before/after)
ansible-playbook playbooks/21-openscap-scan.yml
ansible-playbook playbooks/23-lynis-audit.yml
```
