# Jak działa Projekt 05: Security Operations Center & Compliance

## 1. Wprowadzenie - model mentalny

### Problem
W środowisku produkcyjnym bezpieczeństwo to nie opcja, a konieczność. Audytorzy wymagają zgodności z CIS Benchmark i NIST SP 800-53. Zespół bezpieczeństwa potrzebuje centralnego miejsca do monitorowania zagrożeń, analizy logów i reagowania na incydenty. Ręczne sprawdzanie każdego serwera jest niemożliwe przy skali enterprise.

### Rozwiązanie
Projekt 05 implementuje **dedykowany Security Server (node5)** oraz kompleksowy system bezpieczeństwa:
- **SIEM** (Loki + Promtail) - centralizacja i analiza logów
- **Compliance scanning** (OpenSCAP, Lynis) - automatyczne audyty
- **Hardening** - zabezpieczenie systemów zgodnie z CIS Benchmark
- **Detection** (auditd, AIDE, fail2ban) - wykrywanie zagrożeń

### Miejsce projektu w całości

```
project-00 (Infrastructure)
    │
    ├── project-01 (LAMP)        → Web + Database
    ├── project-02 (Monitoring)  → Prometheus + Grafana (metryki)
    ├── project-03 (Backup)      → Backup & DR
    ├── project-04 (Users)       → Zarządzanie użytkownikami
    │
    └── project-05 (Security)    → SOC, SIEM, Compliance, Hardening
                                   ↑ CHRONI wszystkie powyższe
```

**Kluczowa zasada:** Projekt 05 jest **samodzielny** - wszystkie pliki Ansible są w tym projekcie. Minimalna ingerencja w projekty 00-04 (tylko instalacja agentów i hardening).

---

## 2. Architektura bezpieczeństwa

### 2.1 Dedykowany Security Server (node5)

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                         SECURITY ARCHITECTURE                                │
│                                                                             │
│  ┌───────────────────────────────────────────────────────────────────────┐  │
│  │  🔒 SECURITY ZONE (node5 - security.lab.local - 10.28.0.205)          │  │
│  │                                                                       │  │
│  │  ┌─────────────────┐  ┌─────────────────┐  ┌─────────────────┐       │  │
│  │  │ 📊 SIEM         │  │ 🔍 Compliance   │  │ 📈 Security     │       │  │
│  │  │                 │  │                 │  │    Dashboards   │       │  │
│  │  │ • Loki :3100    │  │ • OpenSCAP      │  │                 │       │  │
│  │  │ • Alertmanager  │  │ • Lynis         │  │ • Grafana :3000 │       │  │
│  │  │   :9093         │  │                 │  │                 │       │  │
│  │  └─────────────────┘  └─────────────────┘  └─────────────────┘       │  │
│  └───────────────────────────────────────────────────────────────────────┘  │
│                                      ▲                                      │
│                                      │ Logi (Promtail)                      │
│                                      │                                      │
│  ┌───────────────────────────────────────────────────────────────────────┐  │
│  │  🏭 PRODUCTION ZONE (node1-4)                                         │  │
│  │                                                                       │  │
│  │  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐  │  │
│  │  │ node1 (Web) │  │ node2 (DB)  │  │ node3 (Mon) │  │ node4 (Bkp) │  │  │
│  │  │             │  │             │  │             │  │             │  │  │
│  │  │ AGENTS:     │  │ AGENTS:     │  │ AGENTS:     │  │ AGENTS:     │  │  │
│  │  │ • Promtail  │  │ • Promtail  │  │ • Promtail  │  │ • Promtail  │  │  │
│  │  │             │  │             │  │             │  │             │  │  │
│  │  │ HARDENING:  │  │ HARDENING:  │  │ HARDENING:  │  │ HARDENING:  │  │  │
│  │  │ • SELinux   │  │ • SELinux   │  │ • SELinux   │  │ • SELinux   │  │  │
│  │  │ • firewalld │  │ • firewalld │  │ • firewalld │  │ • firewalld │  │  │
│  │  │ • auditd    │  │ • auditd    │  │ • auditd    │  │ • auditd    │  │  │
│  │  │ • AIDE      │  │ • AIDE      │  │ • AIDE      │  │ • AIDE      │  │  │
│  │  │ • fail2ban  │  │ • fail2ban  │  │ • fail2ban  │  │ • fail2ban  │  │  │
│  │  └─────────────┘  └─────────────┘  └─────────────┘  └─────────────┘  │  │
│  └───────────────────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────────────────┘
```

### 2.2 Dlaczego oddzielny Security Server?

| Aspekt | SOC na node3 (monitoring) | SOC na node5 (dedykowany) ✅ |
|--------|---------------------------|------------------------------|
| **Separacja obowiązków** | ❌ Mieszanie ról | ✅ Security oddzielony od DevOps |
| **Bezpieczeństwo** | ❌ Kompromitacja = utrata obu | ✅ Izolacja od produkcji |
| **Audyt** | ❌ Trudniejszy | ✅ Dedykowany system dla audytorów |
| **Skalowalność** | ❌ Ograniczona | ✅ Niezależne skalowanie |

---

## 3. SIEM - Loki + Promtail

### 3.1 Jak działa centralizacja logów

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                           LOG FLOW                                          │
│                                                                             │
│   node1                    node5 (Security Server)                          │
│   ┌─────────────┐         ┌─────────────────────────────────────────────┐   │
│   │ /var/log/   │         │                    Loki                     │   │
│   │ • secure    │         │                   :3100                     │   │
│   │ • messages  │         │  ┌─────────────────────────────────────┐    │   │
│   │ • audit.log │         │  │         Time Series Database        │    │   │
│   └──────┬──────┘         │  │                                     │    │   │
│          │                │  │  {host="node1", job="security"}     │    │   │
│          ▼                │  │  "Dec 9 12:00:01 Failed password"   │    │   │
│   ┌─────────────┐         │  │                                     │    │   │
│   │  Promtail   │────────▶│  │  {host="node1", job="audit"}        │    │   │
│   │   :9080     │  HTTP   │  │  "type=USER_LOGIN msg=..."          │    │   │
│   │             │  POST   │  └─────────────────────────────────────┘    │   │
│   └─────────────┘         │                     │                       │   │
│                           │                     ▼                       │   │
│                           │  ┌─────────────────────────────────────┐    │   │
│                           │  │           Grafana :3000             │    │   │
│                           │  │                                     │    │   │
│                           │  │  Dashboard: Security Overview       │    │   │
│                           │  │  - Failed logins per host           │    │   │
│                           │  │  - Audit events timeline            │    │   │
│                           │  │  - Top security events              │    │   │
│                           │  └─────────────────────────────────────┘    │   │
│                           └─────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────────────────────┘
```

### 3.2 Promtail - konfiguracja agenta

Promtail na każdym hoście zbiera logi i wysyła do Loki:

```yaml
# /etc/promtail/promtail-config.yml
clients:
  - url: http://10.28.0.205:3100/loki/api/v1/push

scrape_configs:
  - job_name: security
    static_configs:
      - targets: [localhost]
        labels:
          job: security
          host: node1
          __path__: /var/log/secure

  - job_name: audit
    static_configs:
      - targets: [localhost]
        labels:
          job: audit
          host: node1
          __path__: /var/log/audit/audit.log
```

### 3.3 LogQL - język zapytań

```logql
# Wszystkie failed logins
{job="security"} |= "Failed password"

# Failed logins z konkretnego hosta
{job="security", host="node1"} |= "Failed password"

# Liczba failed logins w ostatniej godzinie
count_over_time({job="security"} |= "Failed password"[1h])

# Top 10 hostów z błędami
topk(10, count_over_time({job="security"} |= "error"[1h]) by (host))
```

---

## 4. Compliance Scanning

### 4.1 OpenSCAP - jak działa

OpenSCAP skanuje system pod kątem zgodności z profilami bezpieczeństwa:

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                         OpenSCAP Scan Flow                                  │
│                                                                             │
│   1. Wczytaj profil (CIS Benchmark)                                         │
│      /usr/share/xml/scap/ssg/content/ssg-rhel9-ds.xml                       │
│                           │                                                 │
│                           ▼                                                 │
│   2. Dla każdej reguły w profilu:                                           │
│      ┌─────────────────────────────────────────────────────────────────┐    │
│      │ Rule: Ensure SSH root login is disabled                         │    │
│      │ Check: grep "^PermitRootLogin" /etc/ssh/sshd_config            │    │
│      │ Expected: PermitRootLogin no                                    │    │
│      │ Result: PASS / FAIL                                             │    │
│      └─────────────────────────────────────────────────────────────────┘    │
│                           │                                                 │
│                           ▼                                                 │
│   3. Generuj raport                                                         │
│      - XML (maszynowy): /var/log/oscap/cis-results.xml                      │
│      - HTML (czytelny): /var/log/oscap/cis-report.html                      │
│                                                                             │
│   4. Oblicz compliance score                                                │
│      Passed: 85 / Total: 100 = 85%                                          │
└─────────────────────────────────────────────────────────────────────────────┘
```

### 4.2 Dostępne profile

| Profil | ID | Użycie |
|--------|-----|--------|
| CIS Benchmark | `xccdf_org.ssgproject.content_profile_cis` | Podstawowy hardening |
| NIST SP 800-53 | `xccdf_org.ssgproject.content_profile_ospp` | Zgodność z NIST |
| DISA STIG | `xccdf_org.ssgproject.content_profile_stig` | Środowiska rządowe |

### 4.3 Lynis - Hardening Index

Lynis to narzędzie do audytu bezpieczeństwa generujące Hardening Index (0-100):

```bash
# Uruchomienie audytu
sudo lynis audit system

# Wynik
Hardening index : 76 [###############    ]
Tests performed : 256
```

**Cele dla projektu:**

| Serwer | Cel minimalny | Cel optymalny |
|--------|---------------|---------------|
| node1 (Web) | 70 | 85 |
| node2 (DB) | 75 | 90 |
| node3 (Monitoring) | 70 | 85 |
| node4 (Backup) | 75 | 90 |
| node5 (Security) | 80 | 90 |

---

## 5. Hardening - Defense in Depth

### 5.1 Model warstwowy

```
┌────────────────────────────────────────────────────────────────────────────┐
│                         DEFENSE IN DEPTH                                    │
│                                                                            │
│  Layer 7: Application    │ Input validation, secure coding                 │
│  ─────────────────────────────────────────────────────────────────────────│
│  Layer 6: Access Control │ SSH keys, sudo, PAM, fail2ban                   │
│  ─────────────────────────────────────────────────────────────────────────│
│  Layer 5: MAC            │ SELinux enforcing, targeted policy              │
│  ─────────────────────────────────────────────────────────────────────────│
│  Layer 4: Audit          │ auditd, AIDE, security logs → SIEM              │
│  ─────────────────────────────────────────────────────────────────────────│
│  Layer 3: Network        │ firewalld zones, rich rules, rate limiting      │
│  ─────────────────────────────────────────────────────────────────────────│
│  Layer 2: Kernel         │ sysctl hardening, ASLR, module blacklist        │
│  ─────────────────────────────────────────────────────────────────────────│
│  Layer 1: Boot           │ GRUB password, secure boot                      │
└────────────────────────────────────────────────────────────────────────────┘
```

### 5.2 Kernel Hardening (sysctl)

```ini
# /etc/sysctl.d/99-security.conf

# Disable IP forwarding
net.ipv4.ip_forward = 0

# Disable ICMP redirects
net.ipv4.conf.all.accept_redirects = 0

# Enable SYN cookies (DDoS protection)
net.ipv4.tcp_syncookies = 1

# Enable ASLR
kernel.randomize_va_space = 2

# Restrict kernel logs
kernel.dmesg_restrict = 1

# Disable core dumps
fs.suid_dumpable = 0
```

### 5.3 SSH Hardening

```ini
# /etc/ssh/sshd_config

# Disable root login
PermitRootLogin no

# Key-only authentication
PubkeyAuthentication yes
PasswordAuthentication no

# Strong ciphers only
Ciphers chacha20-poly1305@openssh.com,aes256-gcm@openssh.com

# Allowed groups
AllowGroups wheel sysadmins ansible

# Session limits
MaxAuthTries 3
ClientAliveInterval 300
```

### 5.4 Firewall (firewalld)

Każdy serwer ma dedykowaną konfigurację firewall w `group_vars/`:

#### node1 (Web Server) - inventory/group_vars/webservers.yml

```yaml
firewall_zone: public
firewall_services:
  - ssh
  - http
  - https
firewall_ports:
  - 9100/tcp   # node_exporter (monitoring)
  - 9117/tcp   # apache_exporter
firewall_rich_rules:
  # Ogranicz SSH do 10 połączeń/min
  - 'rule family="ipv4" service name="ssh" limit value="10/m" accept'
  # node_exporter tylko z monitoring server
  - 'rule family="ipv4" source address="10.28.0.203" port port="9100" protocol="tcp" accept'
  # Promtail → Loki
  - 'rule family="ipv4" source address="10.28.0.205" port port="9080" protocol="tcp" accept'

# SELinux Booleans dla Apache
selinux_booleans:
  - name: httpd_can_network_connect_db
    state: true
  - name: httpd_can_network_connect
    state: true

# AIDE - dodatkowe ścieżki do monitorowania
aide_watch_paths:
  - /var/www
  - /etc/httpd
```

#### node2 (Database Server) - inventory/group_vars/dbservers.yml

```yaml
firewall_zone: public
firewall_services:
  - ssh
firewall_ports:
  - 9100/tcp   # node_exporter
  - 9104/tcp   # mysqld_exporter
firewall_rich_rules:
  # SSH rate limiting
  - 'rule family="ipv4" service name="ssh" limit value="10/m" accept'
  # MariaDB TYLKO z web server (node1)
  - 'rule family="ipv4" source address="10.28.0.201" port port="3306" protocol="tcp" accept'
  # Loguj i blokuj wszystkie inne próby dostępu do DB
  - 'rule family="ipv4" port port="3306" protocol="tcp" log prefix="[DB-BLOCKED] " level="warning" drop'
  # Exportery tylko z monitoring server
  - 'rule family="ipv4" source address="10.28.0.203" port port="9100" protocol="tcp" accept'
  - 'rule family="ipv4" source address="10.28.0.203" port port="9104" protocol="tcp" accept'

# AIDE - dodatkowe ścieżki do monitorowania
aide_watch_paths:
  - /etc/my.cnf
  - /etc/my.cnf.d
  - /var/lib/mysql
```

#### node5 (Security Server) - inventory/group_vars/security_server.yml

```yaml
firewall_services:
  - ssh
firewall_ports:
  - 3100/tcp   # Loki SIEM
  - 1514/tcp   # Wazuh Agent
  - 1514/udp   # Wazuh Agent
  - 1515/tcp   # Wazuh Registration
  - 55000/tcp  # Wazuh API
  - 3000/tcp   # Grafana
  - 9093/tcp   # Alertmanager
  - 9100/tcp   # node_exporter
firewall_rich_rules:
  # Loki - tylko z sieci lab
  - 'rule family="ipv4" source address="10.28.0.0/24" port port="3100" protocol="tcp" accept'
  # Wazuh - tylko z sieci lab
  - 'rule family="ipv4" source address="10.28.0.0/24" port port="1514" protocol="tcp" accept'
  - 'rule family="ipv4" source address="10.28.0.0/24" port port="1515" protocol="tcp" accept'
```

#### Komendy weryfikacji

```bash
# Sprawdź aktywną konfigurację
firewall-cmd --list-all

# Sprawdź rich rules
firewall-cmd --list-rich-rules

# Sprawdź logi zablokowanych połączeń
journalctl -k | grep -i "BLOCKED"
```

---

## 6. Detection - wykrywanie zagrożeń

### 6.1 auditd - System Auditing

Auditd loguje krytyczne zdarzenia systemowe:

```bash
# /etc/audit/rules.d/99-security.rules

# Monitoruj zmiany w /etc/passwd
-w /etc/passwd -p wa -k identity

# Monitoruj użycie sudo
-w /etc/sudoers -p wa -k sudoers

# Monitoruj ładowanie modułów kernela
-a always,exit -F arch=b64 -S init_module -S delete_module -k modules

# Monitoruj nieudane próby dostępu
-a always,exit -F arch=b64 -S open -F exit=-EACCES -k access
```

**Analiza logów:**
```bash
# Wyszukaj zdarzenia
ausearch -k identity -ts today

# Raport
aureport --summary
aureport --login --summary
```

### 6.2 AIDE - File Integrity Monitoring

AIDE wykrywa nieautoryzowane zmiany w plikach:

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                           AIDE Flow                                         │
│                                                                             │
│   1. Inicjalizacja (aide --init)                                            │
│      ┌─────────────────────────────────────────────────────────────────┐    │
│      │ Skanuj system, oblicz hash każdego pliku                        │    │
│      │ /bin/bash → SHA256: abc123...                                   │    │
│      │ /etc/passwd → SHA256: def456...                                 │    │
│      │ Zapisz do /var/lib/aide/aide.db.gz                              │    │
│      └─────────────────────────────────────────────────────────────────┘    │
│                                                                             │
│   2. Codzienny check (aide --check)                                         │
│      ┌─────────────────────────────────────────────────────────────────┐    │
│      │ Porównaj aktualny stan z bazą danych                            │    │
│      │ /bin/bash → SHA256: abc123... ✓ OK                              │    │
│      │ /etc/passwd → SHA256: xyz789... ✗ CHANGED!                      │    │
│      │ /tmp/backdoor → NEW FILE!                                       │    │
│      └─────────────────────────────────────────────────────────────────┘    │
│                                                                             │
│   3. Alert                                                                  │
│      - Log do /var/log/aide/aide-report.txt                                 │
│      - Email do administratora                                              │
└─────────────────────────────────────────────────────────────────────────────┘
```

### 6.3 fail2ban - Intrusion Prevention

fail2ban automatycznie blokuje IP po nieudanych próbach logowania:

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                         fail2ban Flow                                       │
│                                                                             │
│   1. Monitoruj /var/log/secure                                              │
│      "Dec 9 12:00:01 Failed password for root from 192.168.1.100"           │
│      "Dec 9 12:00:02 Failed password for root from 192.168.1.100"           │
│      "Dec 9 12:00:03 Failed password for root from 192.168.1.100"           │
│                                                                             │
│   2. Wykryj pattern (3 failures w 10 min)                                   │
│                                                                             │
│   3. Zablokuj IP przez firewalld                                            │
│      firewall-cmd --add-rich-rule='rule family=ipv4                         │
│        source address=192.168.1.100 reject'                                 │
│                                                                             │
│   4. Po 1 godzinie - odblokuj                                               │
└─────────────────────────────────────────────────────────────────────────────┘
```

---

## 7. Struktura ról Ansible

### 7.1 Organizacja projektu

```
project-05-security-hardening/
├── ansible/
│   ├── ansible.cfg                 # Konfiguracja Ansible
│   ├── inventory/
│   │   ├── hosts.yml               # Własny inventory (node1-5)
│   │   └── group_vars/
│   │       ├── all.yml             # Globalne zmienne security
│   │       ├── security_server.yml # node5 config
│   │       ├── webservers.yml      # node1 hardening
│   │       ├── dbservers.yml       # node2 hardening
│   │       ├── monitoring.yml      # node3 hardening
│   │       └── backup.yml          # node4 hardening
│   │
│   ├── playbooks/
│   │   ├── site.yml                # Master playbook
│   │   ├── 00-security-server-provision.yml
│   │   ├── 01-loki-install.yml
│   │   ├── 10-promtail-agents.yml
│   │   ├── 20-openscap-install.yml
│   │   ├── 21-openscap-scan.yml
│   │   ├── 22-lynis-install.yml
│   │   ├── 23-lynis-audit.yml
│   │   ├── 30-kernel-hardening.yml
│   │   ├── 32-firewall.yml
│   │   ├── 33-ssh-hardening.yml
│   │   ├── 40-auditd.yml
│   │   ├── 41-aide.yml
│   │   └── 42-fail2ban.yml
│   │
│   └── roles/
│       ├── security-server/        # Podstawowa konfiguracja node5
│       ├── loki/                   # Loki SIEM
│       ├── promtail/               # Log collector agent
│       ├── openscap/               # Compliance scanner
│       ├── lynis/                  # Security auditor
│       ├── kernel-hardening/       # sysctl, modules
│       ├── ssh-hardening/          # SSH config
│       ├── firewalld/              # Firewall rules
│       ├── auditd/                 # System auditing
│       ├── aide/                   # File integrity
│       └── fail2ban/               # Intrusion prevention
│
└── docs/
    ├── security-policy.md
    ├── incident-response-plan.md
    ├── openscap-guide.md
    ├── lynis-guide.md
    └── siem-guide.md
```

### 7.2 Przykładowa rola - kernel-hardening

```yaml
# roles/kernel-hardening/tasks/main.yml
- name: Create sysctl security configuration
  ansible.builtin.template:
    src: 99-security.conf.j2
    dest: /etc/sysctl.d/99-security.conf
  notify: Apply sysctl settings

- name: Blacklist unnecessary filesystems
  ansible.builtin.template:
    src: blacklist-filesystems.conf.j2
    dest: /etc/modprobe.d/blacklist-filesystems.conf

- name: Restrict core dumps
  ansible.builtin.lineinfile:
    path: /etc/security/limits.conf
    line: "* hard core 0"
```

---

## 8. Przepływ wdrożenia

### 8.1 Fazy wdrożenia

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                         DEPLOYMENT PHASES                                   │
│                                                                             │
│   FAZA 0: Security Server Setup                                             │
│   ┌─────────────────────────────────────────────────────────────────────┐   │
│   │ 00-security-server-provision.yml  → Podstawowa konfiguracja node5   │   │
│   │ 01-loki-install.yml               → Loki SIEM                       │   │
│   └─────────────────────────────────────────────────────────────────────┘   │
│                                    │                                        │
│                                    ▼                                        │
│   FAZA 1: Agenty na node1-4                                                 │
│   ┌─────────────────────────────────────────────────────────────────────┐   │
│   │ 10-promtail-agents.yml            → Promtail na wszystkich          │   │
│   └─────────────────────────────────────────────────────────────────────┘   │
│                                    │                                        │
│                                    ▼                                        │
│   FAZA 2: Compliance Tools                                                  │
│   ┌─────────────────────────────────────────────────────────────────────┐   │
│   │ 20-openscap-install.yml           → OpenSCAP na wszystkich          │   │
│   │ 21-openscap-scan.yml              → Baseline scan PRZED hardening   │   │
│   │ 22-lynis-install.yml              → Lynis na wszystkich             │   │
│   │ 23-lynis-audit.yml                → Baseline audit                  │   │
│   └─────────────────────────────────────────────────────────────────────┘   │
│                                    │                                        │
│                                    ▼                                        │
│   FAZA 3: Hardening                                                         │
│   ┌─────────────────────────────────────────────────────────────────────┐   │
│   │ 30-kernel-hardening.yml           → sysctl, modules                 │   │
│   │ 32-firewall.yml                   → firewalld per serwer            │   │
│   │ 33-ssh-hardening.yml              → SSH config                      │   │
│   └─────────────────────────────────────────────────────────────────────┘   │
│                                    │                                        │
│                                    ▼                                        │
│   FAZA 4: Detection                                                         │
│   ┌─────────────────────────────────────────────────────────────────────┐   │
│   │ 40-auditd.yml                     → System auditing                 │   │
│   │ 41-aide.yml                       → File integrity                  │   │
│   │ 42-fail2ban.yml                   → Intrusion prevention            │   │
│   └─────────────────────────────────────────────────────────────────────┘   │
│                                    │                                        │
│                                    ▼                                        │
│   FAZA 5: Weryfikacja                                                       │
│   ┌─────────────────────────────────────────────────────────────────────┐   │
│   │ 21-openscap-scan.yml              → Skan PO hardening               │   │
│   │ 23-lynis-audit.yml                → Audit PO hardening              │   │
│   │ Porównaj wyniki PRZED i PO                                          │   │
│   └─────────────────────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────────────────────┘
```

### 8.2 Komendy uruchomienia

```bash
# Przejdź do katalogu projektu
cd project-05-security-hardening/ansible

# Test połączenia
ansible all -m ping

# FAZA 0: Security Server
ansible-playbook playbooks/00-security-server-provision.yml
ansible-playbook playbooks/01-loki-install.yml

# FAZA 1: Agenty
ansible-playbook playbooks/10-promtail-agents.yml

# FAZA 2: Compliance (baseline)
ansible-playbook playbooks/20-openscap-install.yml
ansible-playbook playbooks/21-openscap-scan.yml
ansible-playbook playbooks/22-lynis-install.yml
ansible-playbook playbooks/23-lynis-audit.yml

# FAZA 3: Hardening (ETAPOWO!)
ansible-playbook playbooks/30-kernel-hardening.yml --check --diff
ansible-playbook playbooks/30-kernel-hardening.yml
ansible-playbook playbooks/32-firewall.yml -l node1  # Per node!
ansible-playbook playbooks/33-ssh-hardening.yml

# FAZA 4: Detection
ansible-playbook playbooks/40-auditd.yml
ansible-playbook playbooks/41-aide.yml
ansible-playbook playbooks/42-fail2ban.yml

# FAZA 5: Weryfikacja
ansible-playbook playbooks/21-openscap-scan.yml
ansible-playbook playbooks/23-lynis-audit.yml
```

---

## 9. Weryfikacja wdrożenia

### 9.1 Security Server (node5)

```bash
# Loki
curl http://10.28.0.205:3100/ready
# Expected: ready

# Grafana
curl http://10.28.0.205:3000/api/health
# Expected: {"database":"ok"}
```

### 9.2 Promtail (node1-4)

```bash
# Status usługi
ansible production -m shell -a "systemctl status promtail"

# Test connectivity
ansible production -m shell -a "curl -s http://localhost:9080/targets"
```

### 9.3 Compliance

```bash
# OpenSCAP score
ansible all -m shell -a "grep -c 'pass' /var/log/oscap/cis-results-*.xml"

# Lynis hardening index
ansible all -m shell -a "grep hardening_index /var/log/lynis/report-*.dat"
```

### 9.4 Hardening

```bash
# SELinux
ansible all -m shell -a "getenforce"
# Expected: Enforcing

# Firewall
ansible all -m shell -a "firewall-cmd --state"
# Expected: running

# SSH
ansible all -m shell -a "sshd -T | grep passwordauthentication"
# Expected: passwordauthentication no

# auditd
ansible all -m shell -a "auditctl -s"

# AIDE
ansible all -m shell -a "aide --check 2>&1 | head -5"

# fail2ban
ansible all -m shell -a "fail2ban-client status sshd"
```

---

## 10. Mapowanie do standardów

### 10.1 NIST SP 800-53

| Rodzina kontroli | Kontrole | Implementacja |
|------------------|----------|---------------|
| **AC** (Access Control) | AC-2, AC-3, AC-6 | SSH hardening, sudo, SELinux |
| **AU** (Audit) | AU-2, AU-3, AU-6 | auditd, Loki SIEM |
| **CA** (Assessment) | CA-2, CA-7 | OpenSCAP, Lynis |
| **CM** (Configuration) | CM-2, CM-6 | CIS Benchmark, hardening |
| **IA** (Identification) | IA-2, IA-5 | SSH keys, PAM |
| **IR** (Incident Response) | IR-4, IR-5 | Alertmanager, procedury IR |
| **SC** (System Protection) | SC-7, SC-28 | firewalld, SELinux |
| **SI** (System Integrity) | SI-3, SI-4, SI-7 | AIDE, fail2ban |

### 10.2 CIS Benchmark

| Sekcja | Kontrole | Implementacja |
|--------|----------|---------------|
| 1. Initial Setup | 1.1-1.8 | kernel-hardening, filesystem |
| 3. Network | 3.1-3.5 | sysctl, firewalld |
| 4. Logging | 4.1-4.2 | auditd, rsyslog → Loki |
| 5. Access | 5.1-5.6 | SSH, PAM, sudo |
| 6. Maintenance | 6.1-6.2 | AIDE, permissions |

---

## 11. Integracja z innymi projektami

```
┌──────────────────────────────────────────────────────────────────────────────┐
│                         PROJECT INTEGRATION                                   │
│                                                                              │
│   project-00 (Infrastructure)                                                │
│        │                                                                     │
│        │   project-05 DODAJE: node5 do config.yaml                           │
│        │                                                                     │
│        ├─── project-01 (LAMP)                                                │
│        │        │                                                            │
│        │        └─── project-05 CHRONI:                                      │
│        │             • Promtail → logi Apache, PHP                           │
│        │             • firewalld → HTTP/HTTPS only                           │
│        │             • auditd → monitorowanie /var/www                       │
│        │                                                                     │
│        ├─── project-02 (Monitoring)                                          │
│        │        │                                                            │
│        │        └─── project-05 WSPÓŁPRACUJE:                                │
│        │             • Prometheus (node3) - metryki wydajności               │
│        │             • Loki (node5) - logi bezpieczeństwa                    │
│        │                                                                     │
│        ├─── project-03 (Backup)                                              │
│        │        │                                                            │
│        │        └─── project-05 WYKORZYSTUJE:                                │
│        │             • Backup przed hardening                                │
│        │             • Backup konfiguracji security                          │
│        │                                                                     │
│        └─── project-04 (Users)                                               │
│                 │                                                            │
│                 └─── project-05 WYKORZYSTUJE:                                │
│                      • SSH hardening z project-04                            │
│                      • Użytkowników do audytu                          │
└──────────────────────────────────────────────────────────────────────────────┘
```

---

## 12. Podsumowanie

### Kluczowe umiejętności

| Obszar | Narzędzia | Certyfikacje |
|--------|-----------|--------------|
| **Compliance** | OpenSCAP, Lynis | CISA, ISO 27001 |
| **SIEM** | Loki, Promtail, LogQL | Splunk, CySA+ |
| **Hardening** | CIS Benchmark, sysctl | RHCSA, RHCE, Security+ |
| **Detection** | auditd, AIDE, fail2ban | CySA+, GCIH |
| **Incident Response** | Procedury IR | GCIH, CySA+ |

### Checklist wdrożenia

- [ ] node5 (Security Server) uruchomiony
- [ ] Loki SIEM działa
- [ ] Promtail na wszystkich node'ach
- [ ] OpenSCAP zainstalowany
- [ ] Lynis zainstalowany
- [ ] Baseline scan wykonany
- [ ] Kernel hardening zastosowany
- [ ] SSH hardening zastosowany
- [ ] Firewall skonfigurowany per node
- [ ] auditd aktywny
- [ ] AIDE database utworzona
- [ ] fail2ban aktywny
- [ ] Compliance scan PO hardening
- [ ] Dokumentacja zaktualizowana
