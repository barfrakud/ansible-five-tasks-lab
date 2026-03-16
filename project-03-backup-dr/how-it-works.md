# Jak działa Projekt 03: Backup & Disaster Recovery

## 1. Wprowadzenie - model mentalny

### Problem
W środowisku produkcyjnym dane są najcenniejszym zasobem. Awaria dysku, błąd ludzki, atak ransomware lub katastrofa naturalna mogą spowodować utratę danych. Bez backupu firma może stracić lata pracy w sekundę.

### Rozwiązanie
System backupu automatycznie kopiuje dane z serwerów produkcyjnych na dedykowany serwer backupu. Kopie są tworzone regularnie, przechowywane przez określony czas i mogą być użyte do odtworzenia danych w przypadku awarii.

### Miejsce projektu w całości

Ten projekt (03) backupuje dane utworzone przez wcześniejsze projekty:

```
project-00 (infrastruktura)     → Tworzy maszyny wirtualne
    │
    ├── project-01 (LAMP)       → Tworzy /var/www, bazę webapp_db
    │
    ├── project-02 (Monitoring) → Tworzy /opt/prometheus, /var/lib/grafana
    │
    ├── project-03 (Backup)     → BACKUPUJE wszystko powyższe
    │
    └── project-04 (Users)      → Tworzy użytkowników (opcjonalnie)
```

**Ważne**: Projekt 03 ma sens biznesowy tylko gdy wcześniej wdrożono projekty 01 i/lub 02. Bez nich backupowane byłyby tylko podstawowe katalogi systemowe (`/etc`, `/home`).

### Najważniejsze koncepcje

| Koncepcja | Opis |
|-----------|------|
| **RTO** (Recovery Time Objective) | Maksymalny akceptowalny czas odtworzenia systemu po awarii |
| **RPO** (Recovery Point Objective) | Maksymalna akceptowalna utrata danych (ile godzin danych możemy stracić) |
| **Zasada 3-2-1** | 3 kopie danych, 2 różne media, 1 kopia offsite |
| **GFS** (Grandfather-Father-Son) | Strategia rotacji backupów (daily/weekly/monthly) |
| **Incremental backup** | Kopiowanie tylko zmienionych plików od ostatniego backupu |

---

## 2. Architektura systemu backupu

### 2.1 Model Pull vs Push

W tym projekcie używamy modelu **Pull** - backup server aktywnie pobiera dane z klientów:

```
┌─────────────────────────────────────────────────────────────────────────┐
│                    Dedicated Backup Server (node4)                      │
│                           10.28.0.204                                   │
│                                                                         │
│   ┌─────────────────────────────────────────────────────────────────┐   │
│   │                    Backup Scheduler (cron)                       │   │
│   │                                                                  │   │
│   │   02:00 - backup-files.sh      (daily file backup)               │   │
│   │   02:30 - backup-database.sh   (daily database backup)           │   │
│   │   03:00 - backup-files.sh weekly (Sunday)                        │   │
│   │   04:00 - backup-files.sh monthly (1st day)                      │   │
│   │   05:00 - backup-cleanup.sh    (retention enforcement)           │   │
│   │   06:00 - backup-verify.sh     (integrity check)                 │   │
│   │   07:00 - backup-report.sh     (daily report)                    │   │
│   │                                                                  │   │
│   └─────────────────────────────────────────────────────────────────┘   │
│                              │                                          │
│                              │ SSH + rsync                              │
│                              ▼                                          │
└─────────────────────────────────────────────────────────────────────────┘
         │                           │                           │
         │ Pull                      │ Pull                      │ Pull
         ▼                           ▼                           ▼
  ┌──────────────┐           ┌──────────────┐           ┌──────────────┐
  │    node1     │           │    node2     │           │    node3     │
  │  10.28.0.201 │           │  10.28.0.202 │           │  10.28.0.203 │
  │   (web)      │           │  (database)  │           │  (monitoring)│
  └──────────────┘           └──────────────┘           └──────────────┘
```

### Dlaczego Pull?

| Aspekt | Pull (ten projekt) | Push |
|--------|-------------------|------|
| **Kontrola** | Backup server decyduje kiedy i co pobierać | Klient decyduje kiedy wysyłać |
| **Bezpieczeństwo** | Klucz SSH tylko na backup serverze | Każdy klient ma klucz do backup servera |
| **Firewall** | Backup server musi mieć dostęp do klientów | Klienci muszą mieć dostęp do backup servera |
| **Monitoring** | Łatwe - jeden punkt kontroli | Trudniejsze - wiele punktów |
| **Skalowalność** | Dodanie klienta = zmiana konfiguracji na serwerze | Dodanie klienta = konfiguracja na kliencie |

---

### 2.2 Komponenty systemu

#### Backup Server (node4 - dedykowany)
- **Rola**: Przechowuje wszystkie backupy, uruchamia skrypty backup
- **IP**: 10.28.0.204
- **Storage**: `/backup/` z podkatalogami daily/weekly/monthly/databases
- **Skrypty**: `/opt/backup/scripts/`
- **Logi**: `/var/log/backup/`
- **Użytkownik**: `backup` (UID 5000)

#### Backup Clients (node1, node2, node3)
- **Rola**: Serwery produkcyjne, z których pobierane są dane
- **Konfiguracja**: Klucz SSH backup servera w `/root/.ssh/authorized_keys`
- **Hooki**: `/opt/backup/hooks/` (pre/post backup scripts)

#### Database Server (node2)
- **Rola**: Serwer MariaDB z bazami do backupu
- **Użytkownik DB**: `backup_user` z uprawnieniami SELECT, LOCK TABLES, etc.
- **Metoda**: mysqldump z kompresją gzip

---

### 2.3 Co jest backupowane - definicja ścieżek

Ścieżki do backupu są zdefiniowane w **inventory** - w pliku `inventory/hosts.yml` dla każdego hosta osobno:

#### node1 (webserver)
```yaml
backup_paths:
  - /etc                 # Konfiguracja systemowa
  - /etc/httpd           # Konfiguracja Apache
  - /var/www/company     # Strona firmowa (project-01)
  - /var/www/blog        # Blog WordPress (project-01)
  - /var/www/shop        # Sklep (project-01)
  - /home                # Katalogi domowe użytkowników
has_database: false
```

#### node2 (database)
```yaml
backup_paths:
  - /etc                 # Konfiguracja systemowa
  - /var/lib/mysql       # Pliki danych MariaDB (fizyczny backup)
has_database: true
backup_databases:        # Logiczny backup (mysqldump)
  - blog_db              # Baza dla bloga
  - shop_db              # Baza dla sklepu
```

#### node3 (monitoring)
```yaml
backup_paths:
  - /etc                 # Konfiguracja systemowa
  - /opt/prometheus      # Dane Prometheus (project-02)
  - /opt/alertmanager    # Konfiguracja alertów (project-02)
  - /var/lib/grafana     # Dashboardy Grafana (project-02)
has_database: false
```

#### Gdzie zdefiniować własne ścieżki?

| Plik | Zawartość |
|------|-----------|
| `inventory/hosts.yml` | Ścieżki `backup_paths` i `backup_databases` per host |
| `inventory/group_vars/backup_clients.yml` | Wspólne ustawienia (hooki, firewall) |
| `inventory/group_vars/backup_server.yml` | Konfiguracja serwera backupu |

---

## 3. Strategia backupu - Grandfather-Father-Son (GFS)

### 3.1 Koncepcja GFS

GFS to strategia rotacji backupów zapewniająca optymalny balans między:
- Częstotliwością backupów (RPO)
- Czasem przechowywania (retention)
- Zużyciem miejsca na dysku

```
┌─────────────────────────────────────────────────────────────────────────┐
│                        Grandfather-Father-Son                           │
│                                                                         │
│   MONTHLY (Grandfather)                                                 │
│   ┌─────┬─────┬─────┬─────┬─────┬─────┬─────┬─────┬─────┬─────┬─────┬─────┐
│   │ Jan │ Feb │ Mar │ Apr │ May │ Jun │ Jul │ Aug │ Sep │ Oct │ Nov │ Dec │
│   └─────┴─────┴─────┴─────┴─────┴─────┴─────┴─────┴─────┴─────┴─────┴─────┘
│   Retencja: 12 miesięcy                                                 │
│                                                                         │
│   WEEKLY (Father)                                                       │
│   ┌─────────┬─────────┬─────────┬─────────┐                             │
│   │  Week 1 │  Week 2 │  Week 3 │  Week 4 │                             │
│   └─────────┴─────────┴─────────┴─────────┘                             │
│   Retencja: 4 tygodnie                                                  │
│                                                                         │
│   DAILY (Son)                                                           │
│   ┌─────┬─────┬─────┬─────┬─────┬─────┬─────┐                           │
│   │ Mon │ Tue │ Wed │ Thu │ Fri │ Sat │ Sun │                           │
│   └─────┴─────┴─────┴─────┴─────┴─────┴─────┘                           │
│   Retencja: 7 dni                                                       │
│                                                                         │
└─────────────────────────────────────────────────────────────────────────┘
```

### 3.2 Implementacja w projekcie

| Typ | Harmonogram | Retencja | Typ backupu |
|-----|-------------|----------|-------------|
| Daily | Codziennie 02:00 | 7 dni | Incremental (rsync --link-dest) |
| Weekly | Niedziela 03:00 | 4 tygodnie | Full |
| Monthly | 1. dzień miesiąca 04:00 | 12 miesięcy | Full + archiwum |

### 3.3 Incremental backup z rsync

Rsync z opcją `--link-dest` tworzy "incremental" backup używając hardlinks:

```
Dzień 1 (Full backup):
/backup/daily/node1/20241201_020000/
├── etc/           (100 MB)
├── var/www/       (500 MB)
└── home/          (200 MB)
Total: 800 MB

Dzień 2 (Incremental - tylko 10 MB zmienionych):
/backup/daily/node1/20241202_020000/
├── etc/           → hardlink do 20241201 (0 MB dodatkowe)
├── var/www/       → hardlink + nowe pliki (10 MB)
└── home/          → hardlink do 20241201 (0 MB dodatkowe)
Total na dysku: 10 MB (ale wygląda jak pełny backup!)
```

**Magia hardlinks**: Każdy "incremental" backup wygląda jak pełny backup, ale zajmuje tylko miejsce na zmienione pliki.

---

## 4. Rsync - serce systemu backupu

### 4.1 Co to jest rsync?

Rsync (Remote Sync) to narzędzie do synchronizacji plików, które:
- Kopiuje tylko zmienione części plików (delta transfer)
- Zachowuje uprawnienia, właścicieli, timestamps
- Może działać przez SSH (szyfrowany transfer)
- Obsługuje kompresję podczas transferu

### 4.2 Kluczowe opcje rsync

```bash
rsync -avz --delete \
    --link-dest="${latest_link}${path}" \
    --exclude='*.log' \
    -e "ssh -o StrictHostKeyChecking=no" \
    "backup@${server_ip}:${path}/" \
    "${backup_dir}${path}/"
```

| Opcja | Znaczenie |
|-------|-----------|
| `-a` | Archive mode (zachowaj uprawnienia, właścicieli, symlinki, etc.) |
| `-v` | Verbose (pokazuj co jest kopiowane) |
| `-z` | Compress (kompresuj dane podczas transferu) |
| `--delete` | Usuń pliki w destination, których nie ma w source |
| `--link-dest` | Użyj hardlinks do poprzedniego backupu (incremental) |
| `--exclude` | Wyklucz pliki pasujące do wzorca |
| `-e "ssh ..."` | Użyj SSH jako transportu |

### 4.3 Jak działa --link-dest

```
┌─────────────────────────────────────────────────────────────────────────┐
│                        rsync --link-dest                                │
│                                                                         │
│   Source (node1)          Previous backup         New backup            │
│   /var/www/               /backup/.../latest/     /backup/.../new/      │
│                                                                         │
│   ┌─────────────┐         ┌─────────────┐         ┌─────────────┐       │
│   │ index.html  │ ──────► │ index.html  │ ──────► │ index.html  │       │
│   │ (unchanged) │         │ (inode 123) │         │ (hardlink   │       │
│   │             │         │             │         │  inode 123) │       │
│   └─────────────┘         └─────────────┘         └─────────────┘       │
│                                                                         │
│   ┌─────────────┐         ┌─────────────┐         ┌─────────────┐       │
│   │ style.css   │ ──────► │ style.css   │         │ style.css   │       │
│   │ (CHANGED!)  │         │ (inode 456) │         │ (NEW inode  │       │
│   │             │         │             │         │  789)       │       │
│   └─────────────┘         └─────────────┘         └─────────────┘       │
│                                                                         │
│   Wynik: Nowy backup zajmuje tylko miejsce na zmienione pliki!          │
│                                                                         │
└─────────────────────────────────────────────────────────────────────────┘
```

### 4.4 Symlink "latest"

Po każdym backupie aktualizujemy symlink `latest`:

```bash
rm -f "$latest_link"
ln -s "$backup_dir" "$latest_link"
```

Dzięki temu:
- Skrypty zawsze wiedzą gdzie jest najnowszy backup
- `--link-dest` może użyć `latest` jako referencji
- Restore jest prostszy (zawsze z `latest`)

---

## 5. Backup bazy danych

### 5.1 Architektura - lokalny backup + rsync (best practice)

W środowiskach produkcyjnych **nie używa się zdalnego mysqldump** (wymaga otwartego portu 3306).
Zamiast tego stosuje się architekturę **lokalny dump + rsync**:

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                    ARCHITEKTURA BACKUPU BAZY DANYCH                         │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                             │
│  node2 (database server)              node4 (backup server)                 │
│  ┌─────────────────────────┐         ┌─────────────────────────┐            │
│  │                         │         │                         │            │
│  │  1. Cron (02:30)        │         │                         │            │
│  │     ↓                   │         │                         │            │
│  │  local-db-backup.sh     │         │                         │            │
│  │     ↓                   │         │                         │            │
│  │  mysqldump (localhost)  │         │  2. Cron (02:00)        │            │
│  │     ↓                   │  rsync  │     ↓                   │            │
│  │  /backup/databases/     │ ◄────── │  backup-files.sh        │            │
│  │    blog_db_*.sql.gz     │   SSH   │     ↓                   │            │
│  │    shop_db_*.sql.gz     │         │  /backup/daily/node2/   │            │
│  │                         │         │    /backup/databases/   │            │
│  └─────────────────────────┘         └─────────────────────────┘            │
│                                                                             │
│  Zalety:                                                                    │
│  ✓ Port 3306 zamknięty (tylko SSH)                                          │
│  ✓ Kompresja lokalna (mniejszy transfer)                                    │
│  ✓ backup_user@localhost (prostsze uprawnienia)                             │
│  ✓ Standard branżowy                                                        │
│                                                                             │
└─────────────────────────────────────────────────────────────────────────────┘
```

**Przepływ danych:**
1. **02:30** - Cron na node2 uruchamia `local-db-backup.sh`
2. Skrypt wykonuje `mysqldump` przez socket (localhost)
3. Dump jest kompresowany i zapisywany do `/backup/databases/`
4. **02:00** - Cron na node4 uruchamia `backup-files.sh`
5. Rsync pobiera wszystkie pliki z node2, w tym `/backup/databases/`

### 5.2 mysqldump - jak działa

Mysqldump eksportuje bazę danych do pliku SQL:

```
┌─────────────────────────────────────────────────────────────────────────┐
│                           mysqldump                                     │
│                                                                         │
│   MariaDB                                                               │
│   ┌─────────────────────────────────────────────────────────────────┐   │
│   │  webapp_db                                                      │   │
│   │  ┌─────────┐  ┌─────────┐  ┌─────────┐                          │   │
│   │  │  users  │  │  posts  │  │ comments│                          │   │
│   │  │ (table) │  │ (table) │  │ (table) │                          │   │
│   │  └─────────┘  └─────────┘  └─────────┘                          │   │
│   └─────────────────────────────────────────────────────────────────┘   │
│                              │                                          │
│                              │ mysqldump --single-transaction           │
│                              ▼                                          │
│   ┌─────────────────────────────────────────────────────────────────┐   │
│   │  webapp_db_20241201_023000.sql                                  │   │
│   │                                                                 │   │
│   │  CREATE TABLE users (...);                                      │   │
│   │  INSERT INTO users VALUES (...);                                │   │
│   │  CREATE TABLE posts (...);                                      │   │
│   │  INSERT INTO posts VALUES (...);                                │   │
│   │  ...                                                            │   │
│   └─────────────────────────────────────────────────────────────────┘   │
│                              │                                          │
│                              │ gzip                                     │
│                              ▼                                          │
│   ┌─────────────────────────────────────────────────────────────────┐   │
│   │  webapp_db_20241201_023000.sql.gz  (compressed)                 │   │
│   └─────────────────────────────────────────────────────────────────┘   │
│                                                                         │
└─────────────────────────────────────────────────────────────────────────┘
```

### 5.3 Kluczowe opcje mysqldump

```bash
mysqldump \
    --host="${DB_HOST}" \
    --user="${DB_USER}" \
    --password="${DB_PASS}" \
    --single-transaction \
    --routines \
    --triggers \
    --events \
    --quick \
    "${db_name}" | gzip > "${backup_file}"
```

| Opcja | Znaczenie |
|-------|-----------|
| `--single-transaction` | Spójny snapshot bez blokowania tabel (InnoDB) |
| `--routines` | Eksportuj stored procedures i functions |
| `--triggers` | Eksportuj triggery |
| `--events` | Eksportuj scheduled events |
| `--quick` | Nie buforuj całej tabeli w pamięci |

### 5.4 Użytkownik backup w MariaDB

Użytkownik `backup_user` ma minimalne uprawnienia potrzebne do backupu:

```sql
GRANT SELECT, LOCK TABLES, SHOW VIEW, EVENT, TRIGGER, RELOAD, PROCESS 
ON *.* TO 'backup_user'@'localhost' IDENTIFIED BY 'password';
```

| Uprawnienie | Dlaczego potrzebne |
|-------------|-------------------|
| `SELECT` | Odczyt danych z tabel |
| `LOCK TABLES` | Blokowanie tabel (dla MyISAM) |
| `SHOW VIEW` | Eksport widoków |
| `EVENT` | Eksport scheduled events |
| `TRIGGER` | Eksport triggerów |
| `RELOAD` | Flush logs |
| `PROCESS` | Pokazywanie procesów |

---

## 6. Cron - automatyzacja backupów

### 6.1 Co to jest cron?

Cron to scheduler zadań w Linux. Pozwala uruchamiać skrypty o określonych porach.

### 6.2 Format crontab

```
┌───────────── minuta (0-59)
│ ┌───────────── godzina (0-23)
│ │ ┌───────────── dzień miesiąca (1-31)
│ │ │ ┌───────────── miesiąc (1-12)
│ │ │ │ ┌───────────── dzień tygodnia (0-7, 0 i 7 = niedziela)
│ │ │ │ │
│ │ │ │ │
* * * * * command
```

### 6.3 Harmonogram backupów w projekcie

```
# Daily file backup - codziennie o 02:00
0 2 * * * /opt/backup/scripts/backup-files.sh

# Daily database backup - codziennie o 02:30
30 2 * * * /opt/backup/scripts/backup-database.sh

# Weekly full backup - niedziela o 03:00
0 3 * * 0 /opt/backup/scripts/backup-files.sh weekly

# Monthly archive - 1. dzień miesiąca o 04:00
0 4 1 * * /opt/backup/scripts/backup-files.sh monthly

# Cleanup - codziennie o 05:00
0 5 * * * /opt/backup/scripts/backup-cleanup.sh

# Verification - codziennie o 06:00
0 6 * * * /opt/backup/scripts/backup-verify.sh

# Daily report - codziennie o 07:00
0 7 * * * /opt/backup/scripts/backup-report.sh
```

### 6.4 Ansible cron module

Ansible automatycznie konfiguruje cron:

```yaml
- name: Setup daily file backup cron job
  ansible.builtin.cron:
    name: "Daily file backup"
    user: "{{ backup_user }}"
    hour: "2"
    minute: "0"
    job: "{{ backup_scripts_dir }}/backup-files.sh >> {{ backup_log_dir }}/backup-files.log 2>&1"
    state: present
```

---

## 7. SSH - bezpieczny transport

### 7.1 Dwóch użytkowników SSH w infrastrukturze

Projekt używa **dwóch różnych użytkowników SSH** do różnych celów:

```
┌─────────────────────────────────────────────────────────────────────────┐
│                    Użytkownicy SSH w infrastrukturze                    │
│                                                                         │
│   1. Użytkownik 'ansible' (z projektu 00)                               │
│   ┌─────────────────────────────────────────────────────────────────┐   │
│   │  Control Node (10.28.0.200)                                     │   │
│   │  /home/ansible/.ssh/id_ed25519                                  │   │
│   │                    │                                            │   │
│   │                    │ SSH jako 'ansible'                         │   │
│   │                    ▼                                            │   │
│   │  node1, node2, node3: /home/ansible/.ssh/authorized_keys        │   │
│   │                                                                 │   │
│   │  Cel: Wdrażanie konfiguracji przez Ansible                      │   │
│   └─────────────────────────────────────────────────────────────────┘   │
│                                                                         │
│   2. Użytkownik 'backup' (z tego projektu)                              │
│   ┌─────────────────────────────────────────────────────────────────┐   │
│   │  Backup Server - node4 (10.28.0.204)                            │   │
│   │  /home/backup/.ssh/id_ed25519                                   │   │
│   │                    │                                            │   │
│   │                    │ SSH jako 'root' (dla rsync)                │   │
│   │                    ▼                                            │   │
│   │  node1, node2, node3: /root/.ssh/authorized_keys                │   │
│   │                                                                 │   │
│   │  Cel: Pobieranie backupów (rsync wymaga dostępu root)           │   │
│   └─────────────────────────────────────────────────────────────────┘   │
│                                                                         │
└─────────────────────────────────────────────────────────────────────────┘
```

### Dlaczego dwa użytkownicy?

| Aspekt | Użytkownik `ansible` | Użytkownik `backup` |
|--------|---------------------|---------------------|
| **Lokalizacja klucza** | control node | backup server (node4) |
| **Cel połączenia** | Zarządzanie konfiguracją | Pobieranie backupów |
| **Użytkownik docelowy** | `ansible` (sudo) | `root` (bezpośrednio) |
| **Dlaczego root?** | Nie potrzebuje | rsync musi czytać wszystkie pliki |
| **Utworzony w** | Projekt 00 | Projekt 04 |

### 7.2 Architektura SSH dla backupu

```
┌─────────────────────────────────────────────────────────────────────────┐
│                         SSH Key Authentication                          │
│                                                                         │
│   Backup Server (node4)                                                 │
│   ┌─────────────────────────────────────────────────────────────────┐   │
│   │  /home/backup/.ssh/                                             │   │
│   │  ├── id_ed25519        (private key - SECRET!)                  │   │
│   │  ├── id_ed25519.pub    (public key)                             │   │
│   │  └── config            (SSH client config)                      │   │
│   └─────────────────────────────────────────────────────────────────┘   │
│                              │                                          │
│                              │ Public key distributed to:               │
│                              ▼                                          │
│   ┌─────────────────────────────────────────────────────────────────┐   │
│   │  Backup Clients (node1, node2, node3)                           │   │
│   │  /root/.ssh/authorized_keys                                     │   │
│   │                                                                 │   │
│   │  ssh-ed25519 AAAA... backup@node4                               │   │
│   └─────────────────────────────────────────────────────────────────┘   │
│                                                                         │
└─────────────────────────────────────────────────────────────────────────┘
```

### 7.2 Dlaczego ED25519?

| Algorytm | Rozmiar klucza | Bezpieczeństwo | Wydajność |
|----------|----------------|----------------|-----------|
| RSA | 2048-4096 bit | Dobry | Wolniejszy |
| ECDSA | 256-521 bit | Dobry | Szybki |
| **ED25519** | 256 bit | Najlepszy | Najszybszy |

ED25519 to nowoczesny algorytm oparty na krzywych eliptycznych - krótsze klucze, szybsze operacje, lepsze bezpieczeństwo.

### 7.3 SSH Config dla backup usera

```
# /home/backup/.ssh/config

Host *
    StrictHostKeyChecking no
    UserKnownHostsFile /dev/null
    ConnectTimeout 10
    ServerAliveInterval 60
    IdentityFile /home/backup/.ssh/id_ed25519

Host node1
    HostName 10.28.0.201
    User root

Host node3
    HostName 10.28.0.203
    User root
```

---

## 8. Struktura ról Ansible

### 8.1 Rola common

```
roles/common/
├── tasks/
│   ├── main.yml          # Punkt wejścia
│   ├── packages.yml      # Instalacja rsync, gzip, etc.
│   ├── backup-user.yml   # Tworzenie użytkownika backup
│   └── firewall.yml      # Konfiguracja firewall
├── handlers/
│   └── main.yml
└── defaults/
    └── main.yml
```

**Odpowiedzialność**: Wspólna konfiguracja dla wszystkich hostów - pakiety, użytkownik backup, firewall.

### 8.2 Rola backup-server

```
roles/backup-server/
├── tasks/
│   ├── main.yml          # Punkt wejścia
│   ├── storage.yml       # Tworzenie /backup/*
│   ├── ssh-keys.yml      # Generowanie klucza SSH
│   ├── scripts.yml       # Wdrożenie skryptów
│   └── cron.yml          # Konfiguracja harmonogramu
├── templates/
│   ├── backup-files.sh.j2
│   ├── backup-database.sh.j2
│   ├── backup-verify.sh.j2
│   ├── backup-report.sh.j2
│   ├── backup-cleanup.sh.j2
│   ├── restore-files.sh.j2
│   ├── restore-database.sh.j2
│   └── ssh_config.j2
├── handlers/
│   └── main.yml
└── defaults/
    └── main.yml
```

**Odpowiedzialność**: Konfiguracja serwera backupu - storage, skrypty, cron, klucze SSH.

### 8.3 Rola backup-client

```
roles/backup-client/
├── tasks/
│   ├── main.yml          # Punkt wejścia
│   ├── ssh-access.yml    # Dodanie klucza backup servera
│   ├── hooks.yml         # Pre/post backup hooks
│   └── package-list.yml  # Lista pakietów dla DR
├── templates/
│   ├── pre-backup.sh.j2
│   └── post-backup.sh.j2
└── defaults/
    └── main.yml
```

**Odpowiedzialność**: Konfiguracja klientów - dostęp SSH, hooki, lista pakietów.

### 8.4 Rola database-backup

```
roles/database-backup/
├── tasks/
│   ├── main.yml          # Punkt wejścia
│   ├── mariadb-user.yml  # Tworzenie użytkownika backup w DB
│   └── local-backup.yml  # Katalogi dla backupów DB
├── templates/
│   └── my.cnf.j2         # Konfiguracja klienta MySQL
└── defaults/
    └── main.yml
```

**Odpowiedzialność**: Konfiguracja backupu bazy danych - użytkownik DB, uprawnienia.

---

## 9. Przepływ danych - od źródła do backupu

### 9.1 Backup plików (daily)

```
┌─────────────────────────────────────────────────────────────────────────┐
│                    Daily File Backup Flow                               │
│                                                                         │
│   02:00 - cron uruchamia backup-files.sh                                │
│                              │                                          │
│                              ▼                                          │
│   ┌─────────────────────────────────────────────────────────────────┐   │
│   │  1. Inicjalizacja                                               │   │
│   │     - Utwórz katalog /backup/daily/node1/20241201_020000        │   │
│   │     - Zaloguj start do /var/log/backup/backup-files-*.log       │   │
│   └─────────────────────────────────────────────────────────────────┘   │
│                              │                                          │
│                              ▼                                          │
│   ┌─────────────────────────────────────────────────────────────────┐   │
│   │  2. Dla każdego klienta (node1, node3):                         │   │
│   │     - SSH do klienta                                            │   │
│   │     - rsync każdej ścieżki (/etc, /var/www, /home)              │   │
│   │     - Użyj --link-dest do poprzedniego backupu                  │   │
│   └─────────────────────────────────────────────────────────────────┘   │
│                              │                                          │
│                              ▼                                          │
│   ┌─────────────────────────────────────────────────────────────────┐   │
│   │  3. Finalizacja                                                 │   │
│   │     - Aktualizuj symlink 'latest'                               │   │
│   │     - Zapisz metadane (.backup_metadata)                        │   │
│   │     - Zaloguj zakończenie                                       │   │
│   └─────────────────────────────────────────────────────────────────┘   │
│                              │                                          │
│                              ▼                                          │
│   ┌─────────────────────────────────────────────────────────────────┐   │
│   │  4. Cleanup                                                     │   │
│   │     - Usuń backupy starsze niż 7 dni                            │   │
│   └─────────────────────────────────────────────────────────────────┘   │
│                                                                         │
└─────────────────────────────────────────────────────────────────────────┘
```

### 9.2 Backup bazy danych

```
┌─────────────────────────────────────────────────────────────────────────┐
│                    Database Backup Flow                                 │
│                                                                         │
│   02:30 - cron uruchamia backup-database.sh                             │
│                              │                                          │
│                              ▼                                          │
│   ┌─────────────────────────────────────────────────────────────────┐   │
│   │  1. Połączenie z bazą                                           │   │
│   │     - mysql -u backup_user -p -e "SELECT 1"                     │   │
│   │     - Weryfikacja połączenia                                    │   │
│   └─────────────────────────────────────────────────────────────────┘   │
│                              │                                          │
│                              ▼                                          │
│   ┌─────────────────────────────────────────────────────────────────┐   │
│   │  2. Dla każdej bazy (webapp_db, mysql):                         │   │
│   │     - mysqldump --single-transaction                            │   │
│   │     - Pipe do gzip                                              │   │
│   │     - Zapisz do /backup/databases/webapp_db/                    │   │
│   └─────────────────────────────────────────────────────────────────┘   │
│                              │                                          │
│                              ▼                                          │
│   ┌─────────────────────────────────────────────────────────────────┐   │
│   │  3. Weryfikacja                                                 │   │
│   │     - Sprawdź rozmiar pliku (> 0)                               │   │
│   │     - Aktualizuj symlink *_latest.sql.gz                        │   │
│   └─────────────────────────────────────────────────────────────────┘   │
│                              │                                          │
│                              ▼                                          │
│   ┌─────────────────────────────────────────────────────────────────┐   │
│   │  4. Cleanup                                                     │   │
│   │     - Usuń pliki *.sql.gz starsze niż 7 dni                     │   │
│   └─────────────────────────────────────────────────────────────────┘   │
│                                                                         │
└─────────────────────────────────────────────────────────────────────────┘
```

---

## 10. Weryfikacja backupów

### 10.1 Co sprawdza backup-verify.sh

| Sprawdzenie | Opis | Alert jeśli |
|-------------|------|-------------|
| **Wiek backupu** | Ile godzin od ostatniego backupu | > 26 godzin |
| **Rozmiar backupu** | Czy backup ma sensowny rozmiar | < 10 MB |
| **Miejsce na dysku** | Wolne miejsce na /backup | < 5 GB |
| **Integralność** | Czy pliki są czytelne | Błąd odczytu |

### 10.2 Raport weryfikacji

```
==========================================
Backup Verification Report
==========================================
Date: 2024-12-01 06:00:00
Backup Server: node2
==========================================

=== Disk Space ===
OK: 45000MB free on /backup

=== File Backups ===
OK: node1 backup is 4 hours old
OK: node1 backup size is 250MB
OK: node3 backup is 4 hours old
OK: node3 backup size is 180MB

=== Database Backups ===
OK: webapp_db backup is 3 hours old

==========================================
Summary
==========================================
Errors: 0
Warnings: 0
Status: PASSED
==========================================
```

---

## 11. Disaster Recovery - procedury odtwarzania

### 11.1 Odtworzenie pojedynczego pliku

```bash
# Na backup serverze
sudo -u backup /opt/backup/scripts/restore-files.sh node1 /etc/httpd/conf/httpd.conf

# Lub ręcznie (jako root na docelowym serwerze)
scp /backup/daily/node1/latest/etc/httpd/conf/httpd.conf \
    ansible@10.28.0.201:/tmp/httpd.conf
# Potem na node1: sudo cp /tmp/httpd.conf /etc/httpd/conf/
```

### 11.2 Odtworzenie katalogu

```bash
# Na backup serverze
sudo -u backup /opt/backup/scripts/restore-files.sh node1 /var/www

# Lub ręcznie z rsync (wymaga uprawnień root na docelowym serwerze)
rsync -avz /backup/daily/node1/latest/var/www/ ansible@10.28.0.201:/tmp/www-restore/
# Potem na node1: sudo rsync -av /tmp/www-restore/ /var/www/
```

### 11.3 Odtworzenie bazy danych

```bash
# Na backup serverze
sudo -u backup /opt/backup/scripts/restore-database.sh webapp_db

# Lub ręcznie
gunzip -c /backup/databases/webapp_db/webapp_db_latest.sql.gz | mysql webapp_db
```

### 11.4 Pełne odtworzenie serwera (Bare Metal)

```
┌─────────────────────────────────────────────────────────────────────────┐
│                    Bare Metal Recovery                                  │
│                                                                         │
│   1. Zainstaluj AlmaLinux 9 minimal                                     │
│      - Skonfiguruj sieć (IP, gateway, DNS)                              │
│      - Ustaw hostname                                                   │
│                              │                                          │
│                              ▼                                          │
│   2. Zainstaluj podstawowe pakiety                                      │
│      dnf install -y rsync openssh-clients                               │
│                              │                                          │
│                              ▼                                          │
│   3. Odtwórz /etc z backupu                                             │
│      rsync -avz backup@10.28.0.204:/backup/daily/node1/latest/etc/ /etc/│
│                              │                                          │
│                              ▼                                          │
│   4. Reinstaluj pakiety z listy                                         │
│      cat /etc/packages.list | xargs dnf install -y                      │
│                              │                                          │
│                              ▼                                          │
│   5. Odtwórz dane aplikacji                                             │
│      rsync -avz backup@...:/backup/.../var/www/ /var/www/               │
│                              │                                          │
│                              ▼                                          │
│   6. Przywróć SELinux contexts                                          │
│      restorecon -Rv /etc /var/www                                       │
│                              │                                          │
│                              ▼                                          │
│   7. Uruchom usługi                                                     │
│      systemctl restart httpd php-fpm                                    │
│                                                                         │
└─────────────────────────────────────────────────────────────────────────┘
```

---

## 12. Jinja2 Templates - dynamiczna konfiguracja

### 12.1 Generowanie listy serwerów

W szablonie `backup-files.sh.j2`:

```jinja2
# Serwery do backupu
declare -A SERVERS=(
{% for host in groups['backup_clients'] %}
    ["{{ host }}"]="{{ hostvars[host].ansible_host }}"
{% endfor %}
)
```

Ansible generuje:

```bash
declare -A SERVERS=(
    ["node1"]="10.28.0.201"
    ["node3"]="10.28.0.203"
)
```

### 12.2 Dynamiczne ścieżki backupu

```jinja2
# Katalogi do backupu per host
declare -A BACKUP_PATHS=(
{% for host in groups['backup_clients'] %}
    ["{{ host }}"]="{{ hostvars[host].backup_paths | default(['/etc', '/home']) | join(' ') }}"
{% endfor %}
)
```

Wynik:

```bash
declare -A BACKUP_PATHS=(
    ["node1"]="/etc /var/www /opt/app /home"
    ["node3"]="/etc /opt/prometheus /var/lib/grafana"
)
```

### 12.3 Warunkowe sekcje

```jinja2
{% if backup_alert_on_failure %}
if [ "$errors" -gt 0 ]; then
    mail -s "BACKUP ALERT" "$ALERT_EMAIL" < "$REPORT_FILE"
fi
{% endif %}
```

---

## 13. Bezpieczeństwo

### 13.1 Principle of Least Privilege

| Komponent | Użytkownik | Uprawnienia |
|-----------|------------|-------------|
| Backup scripts | `backup` | Tylko do /backup, /opt/backup, /var/log/backup |
| SSH access | `backup` → `root` | Tylko na klientach backupu |
| MariaDB | `backup_user` | Tylko SELECT, LOCK TABLES (read-only) |

### 13.2 Ansible Vault

Hasła są przechowywane w zaszyfrowanym pliku:

```bash
# Szyfrowanie
ansible-vault encrypt vault/secrets.yml

# Użycie
vars_files:
  - ../vault/secrets.yml
```

### 13.3 Firewall

Backup server ma dostęp SSH tylko do klientów backupu:

```yaml
# Na klientach - dozwól SSH tylko z backup servera
- ansible.posix.firewalld:
    rich_rule: "rule family=ipv4 source address=10.28.0.204 service name=ssh accept"
```

---

## 14. Idempotentność

Playbooki są idempotentne - wielokrotne uruchomienie daje ten sam efekt:

```bash
# Pierwsze uruchomienie
ansible-playbook playbooks/site.yml
# changed=25

# Drugie uruchomienie
ansible-playbook playbooks/site.yml
# changed=0
```

### Jak to działa

1. **Moduł file**: Sprawdza czy katalog istnieje przed utworzeniem
2. **Moduł cron**: Sprawdza czy job już istnieje
3. **Moduł template**: Porównuje checksum przed nadpisaniem
4. **Moduł user**: Sprawdza czy użytkownik istnieje

---

## 15. Monitoring i alerting

### 15.1 Logi

| Log | Ścieżka | Zawartość |
|-----|---------|-----------|
| File backup | `/var/log/backup/backup-files-YYYYMMDD.log` | Szczegóły rsync |
| DB backup | `/var/log/backup/backup-database-YYYYMMDD.log` | Szczegóły mysqldump |
| Verification | `/var/log/backup/backup-verify.log` | Wyniki weryfikacji |
| Report | `/var/log/backup/daily-report-YYYYMMDD.txt` | Dzienny raport |

### 15.2 Alerty

Skrypt `backup-verify.sh` wysyła email jeśli:
- Backup jest starszy niż 26 godzin
- Backup jest mniejszy niż 10 MB
- Brak miejsca na dysku (< 5 GB)
- Brak backupu bazy danych

---

## 16. Podsumowanie

### Kluczowe umiejętności z tego projektu

| Obszar | Umiejętności |
|--------|--------------|
| **Backup** | rsync, incremental, GFS rotation, retention |
| **Database** | mysqldump, single-transaction, kompresja |
| **Automation** | cron, Ansible cron module |
| **Security** | SSH keys, Vault, least privilege |
| **DR** | RTO/RPO, runbooki, procedury restore |
| **Shell** | Bash scripting, error handling, logging |

### Przepływ wdrożenia

```
ansible-playbook playbooks/site.yml
           │
           ├── PLAY 1: Common (all hosts)
           │   └── packages, backup user, firewall
           │
           ├── PLAY 2: Backup Server (node2)
           │   └── storage, SSH keys, scripts, cron
           │
           ├── PLAY 3: Backup Clients (node1, node3)
           │   └── SSH access, hooks, package list
           │
           └── PLAY 4: Database Backup (node2)
               └── MariaDB user, directories
```

### Co dalej?

1. **Testuj restore regularnie** - backup bez testów restore jest bezwartościowy
2. **Monitoruj alerty** - reaguj na ostrzeżenia zanim staną się problemami
3. **Dokumentuj incydenty** - każdy restore to okazja do nauki
4. **Rozważ offsite** - lokalne backupy nie chronią przed katastrofą
