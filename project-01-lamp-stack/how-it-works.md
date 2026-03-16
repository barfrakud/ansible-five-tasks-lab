# Lekcje z Projektu 01: LAMP Stack z Ansible

## 1. O co chodzi w Ansible – model mentalny

- **[Problem]**: Chcesz skonfigurować wiele serwerów (web server, database server) w powtarzalny sposób, bez ręcznego logowania się na każdy i wykonywania tych samych komend.
- **[Rozwiązanie]**: Ansible łączy się przez SSH do zdalnych maszyn i wykonuje na nich zdefiniowane zadania (tasks). Ty opisujesz **pożądany stan** systemu, a Ansible doprowadza do tego stanu.

**Najważniejsza idea**:  
Ansible to narzędzie **deklaratywne** i **idempotentne**:

- **Deklaratywne**: opisujesz CO ma być (np. „Apache ma być zainstalowany"), nie JAK to zrobić krok po kroku.
- **Idempotentne**: wielokrotne uruchomienie tego samego playbooka daje ten sam efekt – jeśli Apache już jest zainstalowany, Ansible nic nie zmieni.

```
┌───────────────────────────────────────────────────────────┐
│                    Control Node (control)                 │
│                      10.28.0.200                          │
│  ┌─────────────────────────────────────────────────────┐  │
│  │                     Ansible                         │  │
│  │  - Playbooks (site.yml)                             │  │
│  │  - Inventory (hosts.yml)                            │  │
│  │  - Roles (common, apache, php, mariadb)             │  │
│  └─────────────────────────────────────────────────────┘  │
└───────────────────────────────────────────────────────────┘
              │ SSH                            │ SSH
              ▼                                ▼
┌─────────────────────────┐       ┌─────────────────────────┐
│   node1 (Web Server)    │       │   node2 (DB Server)     │
│     10.28.0.201         │       │     10.28.0.202         │
│   Apache + PHP          │       │      MariaDB            │
└─────────────────────────┘       └─────────────────────────┘
```

---

## 2. Struktura projektu Ansible – anatomia

### 2.1. Plik `ansible.cfg` – konfiguracja Ansible

Plik `ansible/ansible.cfg` definiuje jak Ansible ma działać:

```ini
[defaults]
inventory = inventory/hosts.yml      # Gdzie szukać listy hostów
roles_path = roles                   # Gdzie są role
vault_password_file = ~/.vault_pass  # Plik z hasłem do vault
host_key_checking = False            # Wyłącz weryfikację SSH (lab)
forks = 10                           # Ile hostów równolegle

[privilege_escalation]
become = True                        # Domyślnie używaj sudo
become_method = sudo
become_user = root

[ssh_connection]
pipelining = True                    # Szybsze połączenia SSH
```

**Kluczowe ustawienia**:
- `inventory` – wskazuje plik z listą serwerów
- `vault_password_file` – automatyczne odszyfrowywanie haseł
- `become = True` – wszystkie taski domyślnie wykonują się jako root
- `pipelining = True` – optymalizacja SSH (mniej połączeń)

---

### 2.2. Inventory – lista hostów

Plik `inventory/hosts.yml` definiuje **na jakich maszynach** Ansible ma działać:

```yaml
all:
  children:
    # Grupa web serverów
    webservers:
      hosts:
        node1:
          ansible_host: 10.28.0.201
          
    # Grupa database serverów
    dbservers:
      hosts:
        node2:
          ansible_host: 10.28.0.202
          
    # Grupa łącząca wszystkie serwery LAMP
    lamp:
      children:
        webservers:
        dbservers:
          
  # Zmienne globalne dla wszystkich hostów
  vars:
    ansible_user: ansible
    ansible_python_interpreter: /usr/bin/python3
```

**Kluczowe koncepcje**:

| Element | Opis |
|---------|------|
| `all` | Specjalna grupa zawierająca wszystkie hosty |
| `children` | Pozwala tworzyć grupy z innych grup |
| `hosts` | Lista konkretnych maszyn |
| `vars` | Zmienne przypisane do grupy/hosta |
| `ansible_host` | Rzeczywisty adres IP lub hostname |

**Hierarchia grup w tym projekcie**:
```
all
├── lamp
│   ├── webservers
│   │   └── node1
│   └── dbservers
│       └── node2
```

Dzięki grupom możesz:
- Uruchomić playbook tylko na web serverach: `ansible-playbook site.yml --limit webservers`
- Definiować zmienne specyficzne dla grupy (np. inne pakiety dla webservers i dbservers)

---

### 2.3. Group Variables – zmienne dla grup

Katalog `inventory/group_vars/` zawiera zmienne dla poszczególnych grup:

```
inventory/group_vars/
├── all.yml          # Zmienne dla WSZYSTKICH hostów
├── webservers.yml   # Zmienne tylko dla web serverów
└── dbservers.yml    # Zmienne tylko dla database serverów
```

#### `all.yml` – zmienne globalne:

```yaml
# Domena
domain_name: lab.local

# Strefa czasowa
timezone: Europe/Warsaw

# Pakiety wspólne dla wszystkich serwerów
common_packages:
  - vim
  - wget
  - curl
  - net-tools
  - policycoreutils-python-utils

# SELinux
selinux_state: enforcing
selinux_policy: targeted

# Sieć
network:
  web_server: 10.28.0.201
  db_server: 10.28.0.202
```

#### `webservers.yml` – zmienne dla web serverów:

```yaml
# Konfiguracja Apache
apache:
  server_admin: admin@lab.local
  document_root: /var/www/html
  vhosts:
    - server_name: webapp.lab.local
      document_root: /var/www/webapp
      server_alias: www.webapp.lab.local

# Konfiguracja PHP
php:
  version: "8.1"
  modules:
    - php
    - php-mysqlnd
    - php-pdo
  ini_settings:
    memory_limit: 256M
    upload_max_filesize: 64M

# SELinux booleans dla Apache
selinux_booleans:
  - name: httpd_can_network_connect_db
    state: true
    persistent: true
```

#### `dbservers.yml` – zmienne dla database serverów:

```yaml
# Konfiguracja MariaDB
mariadb:
  bind_address: "0.0.0.0"
  port: 3306
  max_connections: 100
  innodb_buffer_pool_size: 256M

# Bazy danych do utworzenia
databases:
  - name: webapp_db
    encoding: utf8mb4

# Użytkownicy bazy danych
db_users:
  - name: app_user
    host: "10.28.0.201"    # Tylko web server ma dostęp
    priv: "webapp_db.*:ALL"

# Dozwolone hosty dla połączeń
allowed_hosts:
  - 10.28.0.201  # Tylko web server
```

**Priorytet zmiennych** (od najniższego do najwyższego):
1. `group_vars/all.yml`
2. `group_vars/<group_name>.yml`
3. `host_vars/<host_name>.yml`
4. Zmienne w playbooku
5. Zmienne z linii poleceń (`-e`)

---

## 3. Playbooks – orkiestracja zadań

### 3.1. Master Playbook `site.yml`

Plik `playbooks/site.yml` to główny playbook, który orkiestruje całe wdrożenie:

```yaml
---
# PLAY 1: Wspólna konfiguracja na wszystkich serwerach
- name: Deploy LAMP Stack - Common Configuration
  hosts: lamp                    # Grupa docelowa
  become: true                   # Używaj sudo
  gather_facts: true             # Zbierz informacje o systemie
  vars_files:
    - ../vault/secrets.yml       # Załaduj zaszyfrowane hasła
  
  pre_tasks:                     # Taski przed rolami
    - name: Display deployment information
      ansible.builtin.debug:
        msg: |
          Target Host: {{ inventory_hostname }}
          IP Address: {{ ansible_host }}
          OS: {{ ansible_facts['distribution'] }}
      tags:
        - always                 # Zawsze wykonuj ten task

  roles:                         # Role do wykonania
    - role: common
      tags:
        - common

# PLAY 2: Konfiguracja web serverów
- name: Deploy LAMP Stack - Web Servers
  hosts: webservers              # Tylko web servery
  become: true
  vars_files:
    - ../vault/secrets.yml

  roles:
    - role: apache
      tags: [apache, webserver]
    - role: php
      tags: [php, webserver]

  post_tasks:                    # Taski po rolach
    - name: Verify Apache is running
      ansible.builtin.service_facts:
      register: services_state

# PLAY 3: Konfiguracja database serverów
- name: Deploy LAMP Stack - Database Servers
  hosts: dbservers
  become: true
  vars_files:
    - ../vault/secrets.yml

  roles:
    - role: mariadb
      tags: [mariadb, database]
```

**Anatomia playbooka**:

| Element | Opis |
|---------|------|
| `hosts` | Na jakich maszynach wykonać play |
| `become` | Czy używać privilege escalation (sudo) |
| `gather_facts` | Czy zbierać informacje o systemie |
| `vars_files` | Dodatkowe pliki ze zmiennymi |
| `pre_tasks` | Taski wykonywane PRZED rolami |
| `roles` | Lista ról do wykonania |
| `post_tasks` | Taski wykonywane PO rolach |
| `tags` | Etykiety do selektywnego uruchamiania |

**Kolejność wykonania**:
1. `pre_tasks`
2. `roles` (w kolejności zdefiniowania)
3. `post_tasks`

---

### 3.2. Tagi – selektywne uruchamianie

Tagi pozwalają uruchomić tylko wybrane części playbooka:

```bash
# Tylko rola common
ansible-playbook playbooks/site.yml --tags "common"

# Tylko Apache
ansible-playbook playbooks/site.yml --tags "apache"

# Tylko MariaDB
ansible-playbook playbooks/site.yml --tags "mariadb"

# Wszystko oprócz instalacji pakietów
ansible-playbook playbooks/site.yml --skip-tags "packages"
```

Tag `always` oznacza, że task wykona się zawsze, niezależnie od wybranych tagów.

---

## 4. Role – modularna organizacja kodu

### 4.1. Struktura roli

Role to sposób na organizację kodu Ansible w reużywalne komponenty:

```
roles/
├── common/              # Wspólna konfiguracja
│   ├── tasks/
│   │   ├── main.yml     # Punkt wejścia
│   │   ├── packages.yml
│   │   ├── selinux.yml
│   │   ├── firewall.yml
│   │   ├── timezone.yml
│   │   └── hosts.yml
│   ├── handlers/
│   │   └── main.yml
│   └── templates/
│       ├── chrony.conf.j2
│       └── hosts.j2
├── apache/
├── php/
└── mariadb/
```

**Standardowe katalogi w roli**:

| Katalog | Opis |
|---------|------|
| `tasks/` | Definicje zadań do wykonania |
| `handlers/` | Handlery (reakcje na zmiany) |
| `templates/` | Szablony Jinja2 |
| `files/` | Statyczne pliki do skopiowania |
| `vars/` | Zmienne specyficzne dla roli |
| `defaults/` | Domyślne wartości zmiennych |
| `meta/` | Metadane roli (zależności) |

---

### 4.2. Tasks – serce roli

#### `roles/common/tasks/main.yml` – punkt wejścia:

```yaml
---
- name: Include package installation tasks
  ansible.builtin.include_tasks: packages.yml
  tags:
    - packages
    - common

- name: Include SELinux configuration tasks
  ansible.builtin.include_tasks: selinux.yml
  tags:
    - selinux
    - security

- name: Include firewalld configuration tasks
  ansible.builtin.include_tasks: firewall.yml
  tags:
    - firewall
    - security
```

`main.yml` to punkt wejścia – Ansible automatycznie szuka tego pliku gdy wywołujesz rolę.

#### `roles/common/tasks/packages.yml` – instalacja pakietów:

```yaml
---
- name: Update all packages to latest version
  ansible.builtin.dnf:
    name: "*"
    state: latest
    update_cache: true

- name: Install EPEL repository
  ansible.builtin.dnf:
    name: epel-release
    state: present

- name: Install common packages
  ansible.builtin.dnf:
    name: "{{ common_packages }}"  # Zmienna z group_vars/all.yml
    state: present
```

**Moduł `ansible.builtin.dnf`**:
- `name` – nazwa pakietu lub lista pakietów
- `state: present` – zainstaluj jeśli brak
- `state: latest` – zainstaluj/zaktualizuj do najnowszej wersji
- `state: absent` – usuń pakiet
- `update_cache: true` – odśwież cache repozytorium

---

### 4.3. Handlers – reakcje na zmiany

Handlers to specjalne taski, które wykonują się tylko gdy zostały „powiadomione" (notify):

#### `roles/apache/tasks/configure.yml`:

```yaml
- name: Configure main Apache configuration
  ansible.builtin.template:
    src: httpd.conf.j2
    dest: /etc/httpd/conf/httpd.conf
    owner: root
    group: root
    mode: '0644'
    backup: true
  notify: Restart Apache    # <-- Powiadom handler
```

#### `roles/apache/handlers/main.yml`:

```yaml
---
- name: Restart Apache
  ansible.builtin.systemd:
    name: httpd
    state: restarted

- name: Reload Apache
  ansible.builtin.systemd:
    name: httpd
    state: reloaded

- name: Restore SELinux contexts
  ansible.builtin.command:
    cmd: restorecon -Rv /var/www
  changed_when: true
```

**Kluczowe cechy handlerów**:
1. Wykonują się **tylko raz** na końcu play, nawet jeśli były powiadomione wielokrotnie
2. Wykonują się **tylko gdy** task, który je powiadomił, faktycznie coś zmienił
3. Wykonują się w kolejności **zdefiniowania**, nie powiadomienia

**Przykład**: Jeśli zmienisz `httpd.conf` i `security.conf`, handler `Restart Apache` wykona się tylko raz.

---

## 5. Jinja2 Templates – dynamiczna konfiguracja

### 5.1. Podstawy szablonów

Szablony Jinja2 (pliki `.j2`) pozwalają generować pliki konfiguracyjne z dynamicznymi wartościami:

#### `roles/apache/templates/vhost.conf.j2`:

```jinja2
# VirtualHost Configuration: {{ item.server_name }}
# Managed by Ansible - Do not edit manually

<VirtualHost *:80>
    ServerName {{ item.server_name }}
{% if item.server_alias is defined %}
    ServerAlias {{ item.server_alias }}
{% endif %}
    
    DocumentRoot {{ item.document_root }}
    
    <Directory {{ item.document_root }}>
        Options -Indexes +FollowSymLinks
        AllowOverride All
        Require all granted
    </Directory>
    
    ErrorLog logs/{{ item.server_name }}-error_log
    CustomLog logs/{{ item.server_name }}-access_log combined
    
    <FilesMatch \.php$>
        SetHandler "proxy:unix:/run/php-fpm/www.sock|fcgi://localhost"
    </FilesMatch>
</VirtualHost>
```

**Składnia Jinja2**:

| Składnia | Opis | Przykład |
|----------|------|----------|
| `{{ }}` | Wypisz wartość zmiennej | `{{ item.server_name }}` |
| `{% %}` | Instrukcje sterujące | `{% if ... %}` |
| `{# #}` | Komentarze | `{# To jest komentarz #}` |

---

### 5.2. Instrukcje warunkowe i pętle

#### Warunki `if/elif/else`:

```jinja2
{% if mariadb.slow_query_log %}
# Slow Query Log
slow_query_log = 1
slow_query_log_file = {{ mariadb.slow_query_log_file }}
{% endif %}
```

#### Pętla `for`:

```jinja2
# NTP Servers
{% for server in ntp_servers %}
server {{ server }} iburst
{% endfor %}
```

Wynik (dla `ntp_servers: [0.pl.pool.ntp.org, 1.pl.pool.ntp.org]`):
```
# NTP Servers
server 0.pl.pool.ntp.org iburst
server 1.pl.pool.ntp.org iburst
```

---

### 5.3. Filtry Jinja2

Filtry transformują wartości:

```jinja2
# Wartość boolean na ON/OFF
innodb_file_per_table = {{ 'ON' if mariadb.innodb_file_per_table else 'OFF' }}

# Domyślna wartość jeśli zmienna nie istnieje
max_connections = {{ mariadb.max_connections | default(100) }}

# Łączenie listy w string
allowed_ips = {{ allowed_hosts | join(', ') }}
```

---

### 5.4. Przykład: szablon MariaDB

#### `roles/mariadb/templates/mariadb-server.cnf.j2`:

```jinja2
# MariaDB Server Configuration
# Managed by Ansible - Do not edit manually

[mysqld]
# Network Settings
bind-address = {{ mariadb.bind_address }}
port = {{ mariadb.port }}

# Character Set
character-set-server = {{ mariadb.character_set }}
collation-server = {{ mariadb.collation }}

# InnoDB Settings
innodb_buffer_pool_size = {{ mariadb.innodb_buffer_pool_size }}
innodb_log_file_size = {{ mariadb.innodb_log_file_size }}
innodb_file_per_table = {{ 'ON' if mariadb.innodb_file_per_table else 'OFF' }}

# Connection Settings
max_connections = {{ mariadb.max_connections }}
wait_timeout = {{ mariadb.wait_timeout }}

{% if mariadb.slow_query_log %}
# Slow Query Log
slow_query_log = 1
slow_query_log_file = {{ mariadb.slow_query_log_file }}
long_query_time = {{ mariadb.long_query_time }}
{% endif %}
```

Przy zmiennych z `group_vars/dbservers.yml` wygeneruje:

```ini
[mysqld]
bind-address = 0.0.0.0
port = 3306
character-set-server = utf8mb4
collation-server = utf8mb4_unicode_ci
innodb_buffer_pool_size = 256M
innodb_log_file_size = 64M
innodb_file_per_table = ON
max_connections = 100
wait_timeout = 600

# Slow Query Log
slow_query_log = 1
slow_query_log_file = /var/log/mariadb/slow-query.log
long_query_time = 2
```

---

## 6. Ansible Vault – bezpieczne przechowywanie haseł

### 6.1. Problem

Hasła do bazy danych nie powinny być w plaintext w repozytorium Git.

### 6.2. Rozwiązanie: Ansible Vault

Vault szyfruje pliki z wrażliwymi danymi:

```bash
# Tworzenie pliku z hasłem do vault
echo "TwojeSecureHaslo123!" > ~/.vault_pass
chmod 600 ~/.vault_pass

# Szyfrowanie pliku secrets.yml
ansible-vault encrypt vault/secrets.yml

# Edycja zaszyfrowanego pliku
ansible-vault edit vault/secrets.yml

# Podgląd zawartości
ansible-vault view vault/secrets.yml
```

#### Struktura `vault/secrets.yml` (przed zaszyfrowaniem):

```yaml
# Database passwords
vault_mariadb_root_password: "RootP@ssw0rd2024!"
vault_db_app_password: "AppUserP@ss2024!"
```

#### Po zaszyfrowaniu plik wygląda tak:

```
$ANSIBLE_VAULT;1.1;AES256
61626364656667686970...
```

### 6.3. Użycie w playbooku

```yaml
- name: Deploy LAMP Stack
  hosts: lamp
  vars_files:
    - ../vault/secrets.yml    # Załaduj zaszyfrowane zmienne
```

W taskach używasz zmiennych normalnie:

```yaml
- name: Set MariaDB root password
  community.mysql.mysql_user:
    name: root
    password: "{{ vault_mariadb_root_password }}"
```

### 6.4. Konfiguracja automatycznego odszyfrowywania

W `ansible.cfg`:

```ini
[defaults]
vault_password_file = ~/.vault_pass
```

Dzięki temu nie musisz podawać hasła przy każdym uruchomieniu.

---

## 7. SELinux – Security-Enhanced Linux

### 7.1. Co to jest SELinux?

SELinux to mechanizm **Mandatory Access Control (MAC)** w RHEL/AlmaLinux. Nawet jeśli proces działa jako root, SELinux może mu ograniczyć dostęp.

**Tryby SELinux**:
- `enforcing` – wymusza polityki (blokuje niedozwolone akcje)
- `permissive` – tylko loguje naruszenia, nie blokuje
- `disabled` – wyłączony

### 7.2. Konfiguracja SELinux w Ansible

#### `roles/common/tasks/selinux.yml`:

```yaml
- name: Ensure SELinux is in enforcing mode
  ansible.posix.selinux:
    policy: "{{ selinux_policy }}"    # targeted
    state: "{{ selinux_state }}"      # enforcing
  register: selinux_result

- name: Reboot if SELinux state changed
  ansible.builtin.reboot:
    msg: "Rebooting due to SELinux state change"
    reboot_timeout: 300
  when: selinux_result.reboot_required | default(false)
```

### 7.3. SELinux Booleans

Booleans to przełączniki włączające/wyłączające konkretne uprawnienia:

#### `roles/apache/tasks/selinux.yml`:

```yaml
- name: Configure SELinux booleans for Apache
  ansible.posix.seboolean:
    name: "{{ item.name }}"
    state: "{{ item.state }}"
    persistent: "{{ item.persistent }}"
  loop: "{{ selinux_booleans }}"
```

Zmienne z `group_vars/webservers.yml`:

```yaml
selinux_booleans:
  - name: httpd_can_network_connect_db
    state: true
    persistent: true
  - name: httpd_can_network_connect
    state: true
    persistent: true
```

**Ważne booleans dla LAMP**:

| Boolean | Opis |
|---------|------|
| `httpd_can_network_connect_db` | Apache może łączyć się z bazą danych |
| `httpd_can_network_connect` | Apache może nawiązywać połączenia sieciowe |
| `httpd_can_sendmail` | Apache może wysyłać maile |

### 7.4. SELinux Contexts

Konteksty określają jakie procesy mogą czytać/pisać do jakich plików:

```yaml
- name: Set SELinux context for VirtualHost document roots
  community.general.sefcontext:
    target: "{{ item.document_root }}(/.*)?"
    setype: httpd_sys_content_t
    state: present
  loop: "{{ apache.vhosts }}"
  notify: Restore SELinux contexts
```

Handler przywraca konteksty:

```yaml
- name: Restore SELinux contexts
  ansible.builtin.command:
    cmd: restorecon -Rv /var/www
```

**Typowe konteksty dla Apache**:

| Kontekst | Opis |
|----------|------|
| `httpd_sys_content_t` | Pliki do odczytu przez Apache |
| `httpd_sys_rw_content_t` | Pliki do odczytu i zapisu |
| `httpd_log_t` | Pliki logów Apache |

---

## 8. firewalld – zarządzanie firewallem

### 8.1. Podstawowa konfiguracja

#### `roles/common/tasks/firewall.yml`:

```yaml
- name: Ensure firewalld is installed
  ansible.builtin.dnf:
    name: firewalld
    state: present

- name: Ensure firewalld is running and enabled
  ansible.builtin.systemd:
    name: firewalld
    state: started
    enabled: true

- name: Set default zone to public
  ansible.builtin.command:
    cmd: firewall-cmd --set-default-zone=public
```

### 8.2. Otwieranie portów dla usług

#### `roles/apache/tasks/firewall.yml`:

```yaml
- name: Open HTTP and HTTPS ports in firewall
  ansible.posix.firewalld:
    service: "{{ item }}"
    permanent: true
    state: enabled
    immediate: true
  loop: "{{ apache.firewall_ports }}"  # [http, https]
```

### 8.3. Rich rules – zaawansowane reguły

Dla MariaDB używamy rich rules, aby ograniczyć dostęp tylko do web servera:

#### `roles/mariadb/tasks/firewall.yml`:

```yaml
- name: Open MariaDB port in firewall for allowed hosts
  ansible.posix.firewalld:
    rich_rule: "rule family=ipv4 source address={{ item }} port port={{ mariadb.port }} protocol=tcp accept"
    permanent: true
    state: enabled
    immediate: true
  loop: "{{ allowed_hosts }}"  # [10.28.0.201]
```

Ta reguła oznacza:
- Tylko host `10.28.0.201` (web server)
- Może łączyć się na port `3306` (MariaDB)
- Protokół TCP

**Efekt**: Control node (10.28.0.200) NIE może połączyć się bezpośrednio z bazą danych – tylko przez web server.

---

## 9. Moduły Ansible – najważniejsze w projekcie

### 9.1. Moduł `ansible.builtin.dnf` – zarządzanie pakietami

```yaml
- name: Install Apache HTTP Server
  ansible.builtin.dnf:
    name:
      - httpd
      - httpd-tools
      - mod_ssl
    state: present
```

### 9.2. Moduł `ansible.builtin.systemd` – zarządzanie usługami

```yaml
- name: Ensure Apache is started and enabled
  ansible.builtin.systemd:
    name: httpd
    state: started      # started, stopped, restarted, reloaded
    enabled: true       # Uruchamiaj przy starcie systemu
```

### 9.3. Moduł `ansible.builtin.template` – szablony Jinja2

```yaml
- name: Configure MariaDB server
  ansible.builtin.template:
    src: mariadb-server.cnf.j2
    dest: /etc/my.cnf.d/mariadb-server.cnf
    owner: root
    group: root
    mode: '0644'
    backup: true        # Zrób backup przed nadpisaniem
  notify: Restart MariaDB
```

### 9.4. Moduł `ansible.builtin.file` – zarządzanie plikami/katalogami

```yaml
- name: Create VirtualHost document roots
  ansible.builtin.file:
    path: "{{ item.document_root }}"
    state: directory    # directory, file, link, absent
    owner: apache
    group: apache
    mode: '0755'
    setype: httpd_sys_content_t  # Kontekst SELinux
  loop: "{{ apache.vhosts }}"
```

### 9.5. Moduł `community.mysql.mysql_user` – użytkownicy MySQL/MariaDB

```yaml
- name: Create application database users
  community.mysql.mysql_user:
    name: "{{ item.name }}"
    host: "{{ item.host }}"
    password: "{{ vault_db_app_password }}"
    priv: "{{ item.priv }}"
    state: present
    login_unix_socket: /var/lib/mysql/mysql.sock
  loop: "{{ db_users }}"
```

### 9.6. Moduł `community.mysql.mysql_db` – bazy danych

```yaml
- name: Create application databases
  community.mysql.mysql_db:
    name: "{{ item.name }}"
    encoding: "{{ item.encoding | default('utf8mb4') }}"
    collation: "{{ item.collation | default('utf8mb4_unicode_ci') }}"
    state: present
    login_unix_socket: /var/lib/mysql/mysql.sock
  loop: "{{ databases }}"
```

---

## 10. Pętle w Ansible

### 10.1. Prosta pętla `loop`

```yaml
- name: Install common packages
  ansible.builtin.dnf:
    name: "{{ item }}"
    state: present
  loop:
    - vim
    - wget
    - curl
```

### 10.2. Pętla po zmiennej

```yaml
- name: Configure VirtualHosts
  ansible.builtin.template:
    src: vhost.conf.j2
    dest: "/etc/httpd/conf.d/{{ item.server_name }}.conf"
  loop: "{{ apache.vhosts }}"
```

Gdzie `apache.vhosts` to:
```yaml
vhosts:
  - server_name: webapp.lab.local
    document_root: /var/www/webapp
    server_alias: www.webapp.lab.local
```

W szablonie `item` zawiera cały obiekt:
- `{{ item.server_name }}` → `webapp.lab.local`
- `{{ item.document_root }}` → `/var/www/webapp`

---

## 11. Co się dzieje gdy uruchomisz playbook

### Krok 1: Uruchomienie

```bash
cd ~/project-01-lamp-stack/ansible
ansible-playbook playbooks/site.yml
```

### Krok 2: Ansible parsuje inventory

```
Znalezione hosty:
- node1 (10.28.0.201) → grupa: webservers, lamp
- node2 (10.28.0.202) → grupa: dbservers, lamp
```

### Krok 3: Ładowanie zmiennych

Dla każdego hosta Ansible łączy zmienne:
1. `group_vars/all.yml` (wszystkie hosty)
2. `group_vars/webservers.yml` lub `group_vars/dbservers.yml`
3. `vault/secrets.yml` (odszyfrowane)

### Krok 4: PLAY 1 – Common Configuration

```
PLAY [Deploy LAMP Stack - Common Configuration]
hosts: lamp (node1, node2)

TASK [common : Install common packages]
  node1: ok (pakiety już zainstalowane)
  node2: ok

TASK [common : Ensure SELinux is in enforcing mode]
  node1: ok
  node2: ok

TASK [common : Ensure firewalld is running]
  node1: ok
  node2: ok
```

### Krok 5: PLAY 2 – Web Servers

```
PLAY [Deploy LAMP Stack - Web Servers]
hosts: webservers (tylko node1)

TASK [apache : Install Apache HTTP Server]
  node1: changed (zainstalowano httpd)

TASK [apache : Configure main Apache configuration]
  node1: changed (skopiowano httpd.conf)

TASK [php : Install PHP modules]
  node1: changed (zainstalowano php-*)

RUNNING HANDLER [apache : Restart Apache]
  node1: changed (zrestartowano httpd)
```

### Krok 6: PLAY 3 – Database Servers

```
PLAY [Deploy LAMP Stack - Database Servers]
hosts: dbservers (tylko node2)

TASK [mariadb : Install MariaDB server]
  node2: changed

TASK [mariadb : Set MariaDB root password]
  node2: changed

TASK [mariadb : Create application databases]
  node2: changed (utworzono webapp_db)

TASK [mariadb : Create application database users]
  node2: changed (utworzono app_user)
```

### Krok 7: Podsumowanie

```
PLAY RECAP
node1: ok=25  changed=12  unreachable=0  failed=0
node2: ok=18  changed=10  unreachable=0  failed=0
```

---

## 12. Idempotentność – drugie uruchomienie

Przy drugim uruchomieniu:

```bash
ansible-playbook playbooks/site.yml
```

Wynik:
```
PLAY RECAP
node1: ok=25  changed=0  unreachable=0  failed=0
node2: ok=18  changed=0  unreachable=0  failed=0
```

**`changed=0`** oznacza, że system jest już w pożądanym stanie – Ansible nic nie musiał zmieniać.

---

## 13. Weryfikacja wdrożenia

### Test z Control Node

```bash
# Test strony głównej
curl http://10.28.0.201/

# Test PHP
curl http://10.28.0.201/info.php

# Test połączenia z bazą danych
curl http://10.28.0.201/db-test.php
```

### Test połączenia z bazą

```bash
# Z web servera (powinno działać)
ssh ansible@10.28.0.201
mysql -h 10.28.0.202 -u app_user -p webapp_db

# Z control node (powinno być zablokowane przez firewall)
mysql -h 10.28.0.202 -u app_user -p webapp_db
# Connection refused
```

### Sprawdzenie SELinux

```bash
ssh ansible@10.28.0.201 "getenforce"
# Enforcing

ssh ansible@10.28.0.201 "getsebool httpd_can_network_connect_db"
# httpd_can_network_connect_db --> on
```

### Sprawdzenie firewall

```bash
ssh ansible@10.28.0.202 "sudo firewall-cmd --list-rich-rules"
# rule family="ipv4" source address="10.28.0.201" port port="3306" protocol="tcp" accept
```

---

## 14. Dobre praktyki Ansible

### 14.1. Organizacja kodu

- **Używaj ról** – nie pisz wszystkiego w jednym playbooku
- **Dziel taski na pliki** – `install.yml`, `configure.yml`, `firewall.yml`
- **Używaj group_vars** – nie hardcoduj wartości w taskach

### 14.2. Bezpieczeństwo

- **Vault dla haseł** – nigdy nie commituj plaintext haseł
- **SELinux enforcing** – nie wyłączaj dla wygody
- **Firewall z rich rules** – ograniczaj dostęp do minimum

### 14.3. Idempotentność

- **Używaj `state: present`** zamiast skryptów instalacyjnych
- **Unikaj `shell`/`command`** gdy istnieje dedykowany moduł
- **Używaj `changed_when`** dla komend, które zawsze raportują changed

### 14.4. Dokumentacja

- **Komentarze w szablonach**: `# Managed by Ansible - Do not edit manually`
- **Tagi** – pozwalają na selektywne uruchamianie
- **README** – dokumentuj jak uruchomić playbook

---

## 15. Podsumowanie

W tym projekcie nauczyłeś się:

| Obszar | Umiejętności |
|--------|--------------|
| **Ansible Basics** | Playbooks, inventory, group_vars, tags |
| **Ansible Roles** | Struktura ról, tasks, handlers, templates |
| **Jinja2 Templates** | Zmienne, warunki, pętle, filtry |
| **Ansible Vault** | Szyfrowanie haseł |
| **Apache** | Instalacja, konfiguracja, VirtualHost |
| **MariaDB** | Instalacja, zabezpieczenie, użytkownicy, bazy |
| **PHP** | Moduły, php.ini, PHP-FPM |
| **SELinux** | Tryby, booleans, konteksty |
| **firewalld** | Usługi, porty, rich rules |

---

## 16. Eksperymenty do samodzielnego wykonania

1. **Zmień konfigurację PHP**:
   - Edytuj `group_vars/webservers.yml`
   - Zmień `memory_limit` na `512M`
   - Uruchom: `ansible-playbook playbooks/site.yml --tags "php"`
   - Sprawdź: `curl http://10.28.0.201/info.php | grep memory_limit`

2. **Dodaj nowy VirtualHost**:
   - Dodaj wpis do `apache.vhosts` w `group_vars/webservers.yml`
   - Uruchom: `ansible-playbook playbooks/site.yml --tags "vhosts"`

3. **Sprawdź idempotentność**:
   - Uruchom playbook dwukrotnie
   - Przy drugim uruchomieniu powinno być `changed=0`

4. **Test SELinux**:
   - Wyłącz boolean: `sudo setsebool httpd_can_network_connect_db off`
   - Sprawdź czy `db-test.php` przestanie działać
   - Uruchom playbook – Ansible przywróci poprawny stan

---

## 17. Ściąga: Czytanie logów Ansible

### 🎯 PLAY
```
PLAY [opis] -> blok zadań dla grupy hostów (z sekcji hosts: w playbooku)
```

### 🧩 TASK
```
TASK [rola : nazwa]  -> pojedyncze zadanie, często z roli
Linia pod spodem     -> czas startu, czas trwania poprzedniego taska, czas całkowity
```

### ✅ Statusy zadań

| Status | Znaczenie |
|--------|-----------|
| `ok: [host]` | Zadanie wykonane, bez zmian w systemie |
| `changed: [host]` | Zadanie wprowadziło zmianę (instalacja, modyfikacja pliku, itp.) |
| `skipping: [host]` | Zadanie pominięte (warunek `when`, tagi, inna grupa hostów) |
| `failed: [host]` | Błąd (wtedy play się zatrzymuje, chyba że `ignore_errors`) |
| `unreachable: [host]` | Ansible nie może połączyć się z hostem (SSH, sieć) |

### 📂 INCLUDE / IMPORT
```
included: /ścieżka/do/tasks.yml for host
```
Ansible dołączył dodatkowy plik z zadaniami (`include_tasks`/`import_tasks`, zwykle z roli).

### 🔁 Pętle
```
ok: [host] => (item=...)
```
Zadanie wykonywane w pętli po elementach listy (`loop`/`with_items`).

### 💬 DEBUG / MSG
```
ok: [host] => { "msg": "..." }
```
Wynik modułu `debug:` – komunikat informacyjny (baner, opis, itp.).

### ⏱ Czas
```
Wednesday ... (0:00:02.434)  0:03:12.150
             │                │
             │                └─ łączny czas działania playbooka
             └─ czas trwania poprzedniego zadania
```

### ⚠ Ostrzeżenia
```
[WARNING] / [DEPRECATION WARNING]
```
Ostrzeżenia, nie błędy – informują o przestarzałych funkcjach lub konfiguracji.

### 📊 PLAY RECAP
```
node1: ok=25  changed=12  unreachable=0  failed=0  skipped=3  rescued=0  ignored=0
```

| Pole | Znaczenie |
|------|-----------|
| `ok` | Liczba tasków zakończonych sukcesem |
| `changed` | Ile tasków faktycznie coś zmieniło |
| `unreachable` | Host niedostępny (problem z SSH) |
| `failed` | Taski zakończone błędem |
| `skipped` | Taski pominięte |
| `rescued` | Taski uratowane przez blok `rescue` |
| `ignored` | Błędy zignorowane przez `ignore_errors: true` |
