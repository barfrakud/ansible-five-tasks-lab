# Usage — Jak korzystać z rozwiązania

## Projekt 00 — Infrastruktura Lab

### Zarządzanie maszynami

```bash
cd project-00-infrastructure/vagrant

vagrant up                    # Uruchom wszystkie enabled maszyny
vagrant up control node1      # Uruchom wybrane maszyny
vagrant halt                  # Zatrzymaj (zachowaj dane)
vagrant destroy -f            # Usuń całkowicie
vagrant snapshot save clean   # Snapshot przed ryzykowną zmianą
vagrant snapshot restore clean
```

### Dodanie nowego node'a

1. Edytuj `config.yaml` — ustaw `enabled: true` dla wybranego node
2. `vagrant up nodeX`
3. `vagrant provision control --provision-with "Distribute SSH Keys,Verify Ansible Connectivity"`

---

## Projekt 01 — LAMP Stack

### Weryfikacja stron WWW

```bash
# Z control node
curl -H "Host: company.lab.local" http://10.28.0.201/
curl -H "Host: blog.lab.local" http://10.28.0.201/db-test.php
curl -H "Host: shop.lab.local" http://10.28.0.201/db-test.php
```

### Weryfikacja usług

```bash
# Apache + PHP-FPM
ansible webservers -m shell -a "systemctl status httpd php-fpm"

# MariaDB
ansible dbservers -m shell -a "systemctl status mariadb"

# SELinux
ansible all -m shell -a "getenforce"

# Firewall
ansible all -m shell -a "firewall-cmd --list-all"
```

### Wdrożenie wybranych komponentów

```bash
ansible-playbook playbooks/site.yml --tags "apache"    # Tylko Apache
ansible-playbook playbooks/site.yml --tags "mariadb"   # Tylko MariaDB
ansible-playbook playbooks/site.yml --tags "php"       # Tylko PHP
```

---

## Projekt 02 — Monitoring Stack

### Dostęp do UI

| Usługa | URL | Dane logowania |
|--------|-----|----------------|
| Prometheus | http://10.28.0.203:9090 | — |
| Grafana | http://10.28.0.203:3000 | admin / (z vault) |
| Alertmanager | http://10.28.0.203:9093 | — |
| Mailhog | http://10.28.0.203:8025 | — |

### Przydatne zapytania PromQL

```promql
# CPU usage per serwer
100 - (avg by(instance) (irate(node_cpu_seconds_total{mode="idle"}[5m])) * 100)

# Wolna pamięć (%)
node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes * 100

# Status stron (1=UP, 0=DOWN)
probe_success

# Requesty Apache na sekundę
rate(apache_accesses_total[5m])
```

### Test alertów

```bash
# Wygeneruj obciążenie CPU na node1
ssh ansible@10.28.0.201 "sudo dnf install -y stress && stress --cpu 4 --timeout 300"

# Po ~5 min sprawdź:
# - Prometheus: http://10.28.0.203:9090/alerts (FIRING)
# - Mailhog: http://10.28.0.203:8025 (email z alertem)
```

---

## Projekt 03 — Backup & Disaster Recovery

### Ręczne uruchomienie backupu

```bash
# Backup plików (z backup servera)
ansible-playbook playbooks/run-backup.yml

# Backup z określonym typem
ansible-playbook playbooks/run-backup.yml -e type=weekly

# Weryfikacja backupów
ansible-playbook playbooks/verify-backup.yml
```

### Sprawdzenie stanu backupów

```bash
# Struktura backupu na node4
ssh ansible@10.28.0.204 "sudo ls -la /backup/daily/"

# Sprawdź backup 3 stron WWW
ssh ansible@10.28.0.204 "sudo ls /backup/daily/node1/latest/var/www/"

# Sprawdź backup baz danych
ssh ansible@10.28.0.204 "sudo ls /backup/daily/node2/latest/backup/databases/"

# Harmonogram cron
ssh ansible@10.28.0.204 "sudo crontab -l -u backup"

# Weryfikacja automatyczna
ssh ansible@10.28.0.204 "sudo -u backup /opt/backup/scripts/backup-verify.sh"
```

### Odtwarzanie (restore)

```bash
# Restore plików
ssh ansible@10.28.0.204 "sudo -u backup /opt/backup/scripts/restore-files.sh node1 latest"

# Restore bazy danych
ssh ansible@10.28.0.204 "sudo -u backup /opt/backup/scripts/restore-database.sh blog_db latest"

# Lub przez playbook
ansible-playbook playbooks/restore.yml
```

---

## Projekt 04 — Zarządzanie użytkownikami

### Dodanie nowego użytkownika

1. Edytuj `vars/users.yml` — dodaj nowy wpis w sekcji `users`
2. Utwórz klucz SSH: `ssh-keygen -t ed25519 -C "user@lab.local"`
3. Skopiuj klucz publiczny do `files/ssh-keys/username.pub`
4. Dodaj hasło do `vault/user-passwords.yml`
5. Uruchom: `ansible-playbook playbooks/users.yml`

### Offboarding użytkownika

```bash
# Usunięcie konkretnego użytkownika
ansible-playbook playbooks/remove-users.yml -e "target_user=former_employee"

# Lub dodaj użytkownika do sekcji removed_users w vars/users.yml
# i uruchom playbook
ansible-playbook playbooks/remove-users.yml
```

Offboarding automatycznie:
- Tworzy backup katalogu domowego (`/var/backups/users/`)
- Zabija procesy użytkownika
- Usuwa konto, crontab, mail, sudoers
- Loguje operację do `/var/log/user_management.log`

### Weryfikacja

```bash
# Sprawdź czy użytkownicy istnieją
ansible production -m shell -a "id sysadmin"

# Sprawdź klucze SSH
ansible production -m shell -a "cat /home/sysadmin/.ssh/authorized_keys"

# Sprawdź sudo
ansible production -m shell -a "sudo -l -U sysadmin"

# Sprawdź konfigurację SSH
ansible production -m shell -a "sshd -T | grep -i permitrootlogin"
```

## Projekt 05 — Security Operations

### Sprawdzenie compliance

```bash
# Uruchom skan OpenSCAP (CIS Benchmark)
ansible-playbook playbooks/21-openscap-scan.yml

# Raporty HTML na serwerach: /var/log/oscap/cis-report-YYYY-MM-DD.html

# Uruchom audyt Lynis
ansible-playbook playbooks/23-lynis-audit.yml

# Hardening Index w raporcie: /var/log/lynis/summary-YYYY-MM-DD.txt
```

### Przeglądanie logów (SIEM)

```bash
# Loki API — sprawdź czy zbiera logi
curl -s http://10.28.0.205:3100/loki/api/v1/labels | jq

# Grafana Security — dashboardy
# http://10.28.0.205:3000
```

### Sprawdzenie stanu bezpieczeństwa

```bash
# Status fail2ban
ansible hardening_targets -m shell -a "fail2ban-client status sshd"

# Status auditd
ansible hardening_targets -m shell -a "auditctl -s"

# Sprawdzenie integralności plików (AIDE)
ansible hardening_targets -m shell -a "/usr/local/bin/aide-check.sh"

# Status firewalld
ansible all -m shell -a "firewall-cmd --list-all"

# Status SELinux
ansible all -m shell -a "getenforce"
```

### Incident Response

W przypadku podejrzanego zdarzenia:

1. **Sprawdź logi** w Grafana/Loki na node5
2. **Sprawdź auditd**: `ausearch -ts recent -i`
3. **Sprawdź fail2ban**: `fail2ban-client status sshd`
4. **Sprawdź AIDE**: `aide --check`
5. **Izoluj** zagrożony host: `ansible-playbook playbooks/32-firewall.yml -l nodeX` (z restrykcyjnymi regułami)
