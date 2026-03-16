# Lekcje z Projektu 04: Centralne Zarządzanie Użytkownikami i SSH

## 1. O co chodzi w tym projekcie – model mentalny

- **[Problem]**: W środowisku enterprise masz dziesiątki serwerów i dziesiątki użytkowników. Każdy użytkownik potrzebuje konta na odpowiednich serwerach z właściwymi uprawnieniami. Ręczne zarządzanie to koszmar – błędy, niespójności, problemy z audytem.
- **[Rozwiązanie]**: Centralna definicja użytkowników w jednym pliku YAML. Ansible automatycznie tworzy konta, dystrybuuje klucze SSH, konfiguruje sudo i politykę haseł na wszystkich serwerach.

**Najważniejsza idea**:  
**Single Source of Truth** – jeden plik `users.yml` definiuje WSZYSTKICH użytkowników. Zmiana w tym pliku automatycznie propaguje się na wszystkie serwery.

```
┌──────────────────────────────────────────────────────────────────────────────┐
│                         Bridged Network: 10.28.0.0/24                         │
│                                                                              │
│  ┌─────────────────────────────────────────────────────────────────────────┐ │
│  │                    Ansible Control Node (control)                        │ │
│  │                           10.28.0.200                                    │ │
│  │  ┌───────────────────────────────────────────────────────────────────┐  │ │
│  │  │              users.yml (User Database)                            │  │ │
│  │  │  ┌─────────┐  ┌─────────┐  ┌─────────┐  ┌─────────┐  ┌─────────┐  │  │ │
│  │  │  │  admin1 │  │  admin2 │  │  dev1   │  │  dev2   │  │  dba1   │  │  │ │
│  │  │  │ (sudo)  │  │ (sudo)  │  │ (dev)   │  │ (dev)   │  │ (dba)   │  │  │ │
│  │  │  └─────────┘  └─────────┘  └─────────┘  └─────────┘  └─────────┘  │  │ │
│  │  └───────────────────────────────────────────────────────────────────┘  │ │
│  └─────────────────────────────────────────────────────────────────────────┘ │
│         │                         │                         │                │
│         │ SSH (Key-based)         │                         │                │
│         ▼                         ▼                         ▼                │
│  ┌──────────────┐          ┌──────────────┐          ┌──────────────┐        │
│  │    node1     │          │    node2     │          │    node3     │        │
│  │  10.28.0.201 │          │  10.28.0.202 │          │  10.28.0.203 │        │
│  │   (web)      │          │    (db)      │          │   (app)      │        │
│  │ admin1,2 ✓   │          │ admin1,2 ✓   │          │ admin1,2 ✓   │        │
│  │ dev1,2 ✓     │          │ dba1 ✓       │          │ dev1 ✓       │        │
│  └──────────────┘          └──────────────┘          └──────────────┘        │
└──────────────────────────────────────────────────────────────────────────────┘
```

---

## 2. Struktura projektu – anatomia

### 2.1. Przegląd katalogów

```
project-04-user-ssh-management/
├── ansible/
│   ├── ansible.cfg              # Konfiguracja Ansible
│   ├── inventory/
│   │   ├── hosts.yml            # Lista serwerów
│   │   └── group_vars/          # Zmienne dla grup
│   │       ├── all.yml          # Globalne (SSH, password policy)
│   │       ├── webservers.yml
│   │       ├── dbservers.yml
│   │       ├── monitoring.yml
│   │       └── backup.yml
│   ├── playbooks/
│   │   ├── site.yml             # Master playbook
│   │   ├── users.yml            # Tylko użytkownicy
│   │   ├── ssh-hardening.yml    # Tylko SSH
│   │   └── remove-users.yml     # Offboarding
│   ├── roles/
│   │   ├── users/               # Zarządzanie użytkownikami
│   │   ├── ssh/                 # SSH hardening
│   │   ├── sudo/                # Konfiguracja sudo
│   │   └── password-policy/     # Polityka haseł (PAM)
│   ├── vars/
│   │   └── users.yml            # Definicja użytkowników
│   ├── files/
│   │   └── ssh-keys/            # Klucze publiczne SSH
│   └── vault/
│       └── user-passwords.yml   # Zaszyfrowane hasła
└── docs/
    ├── user-onboarding.md
    ├── user-offboarding.md
    └── ssh-policy.md
```

---

## 3. Definicja użytkowników – serce projektu

### 3.1. Struktura pliku users.yml

Plik `vars/users.yml` to centralna baza użytkowników:

```yaml
# Grupy systemowe
user_groups:
  - name: sysadmins
    gid: 2000
  - name: developers
    gid: 2001
  - name: dbadmins
    gid: 2002

# Użytkownicy
users:
  - username: admin1
    comment: "Jan Kowalski - Senior Admin"
    uid: 3001
    groups:
      - sysadmins
      - wheel
    shell: /bin/bash
    ssh_key_file: admin1.pub
    sudo_commands: "ALL"
    sudo_nopasswd: false
    state: present
    servers:
      - all
```

**Kluczowe pola**:

| Pole | Opis | Przykład |
|------|------|----------|
| `username` | Nazwa konta Linux | `sysadmin` |
| `uid` | Unikalny identyfikator użytkownika | `3001` |
| `groups` | Lista grup, do których należy | `[sysadmins, wheel]` |
| `ssh_key_file` | Nazwa pliku z kluczem publicznym | `sysadmin.pub` |
| `sudo_commands` | Dozwolone komendy sudo | `ALL` lub `/usr/bin/systemctl *` |
| `sudo_nopasswd` | Czy sudo bez hasła | `true/false` |
| `servers` | Na których serwerach utworzyć | `[all]` lub `[webservers, monitoring]` |

### 3.2. Kontrola dostępu do serwerów

Pole `servers` kontroluje, na których serwerach użytkownik ma konto:

```yaml
# Administrator - dostęp wszędzie
- username: sysadmin
  servers:
    - all

# Web administrator - tylko web serwery
- username: webmaster
  servers:
    - webservers

# DBA - tylko serwery bazodanowe
- username: dba
  servers:
    - dbservers
```

**Logika w Ansible**:

```yaml
when:
  - >-
    'all' in item.servers or
    (inventory_hostname in groups['webservers'] and 'webservers' in item.servers) or
    (inventory_hostname in groups['dbservers'] and 'dbservers' in item.servers)
```

---

## 4. Rola users – zarządzanie kontami

### 4.1. Struktura roli

```
roles/users/
├── tasks/
│   ├── main.yml      # Punkt wejścia
│   ├── groups.yml    # Tworzenie grup
│   ├── create.yml    # Tworzenie użytkowników
│   ├── ssh-keys.yml  # Dystrybucja kluczy SSH
│   └── remove.yml    # Usuwanie użytkowników
└── defaults/
    └── main.yml      # Domyślne wartości
```

### 4.2. Tworzenie grup systemowych

`roles/users/tasks/groups.yml`:

```yaml
- name: Create user groups
  ansible.builtin.group:
    name: "{{ item.name }}"
    gid: "{{ item.gid }}"
    state: present
  loop: "{{ user_groups }}"
```

**Moduł `ansible.builtin.group`**:
- `name` – nazwa grupy
- `gid` – Group ID (unikalny numer)
- `state: present` – utwórz jeśli nie istnieje

### 4.3. Tworzenie kont użytkowników

`roles/users/tasks/create.yml`:

```yaml
- name: Create user accounts
  ansible.builtin.user:
    name: "{{ item.username }}"
    comment: "{{ item.comment }}"
    uid: "{{ item.uid }}"
    groups: "{{ item.groups | join(',') }}"
    shell: "{{ item.shell | default('/bin/bash') }}"
    password: "{{ user_passwords[item.username] | password_hash('sha512') }}"
    create_home: true
    state: present
    update_password: on_create
  loop: "{{ users }}"
  when:
    - item.state == 'present'
    - "'all' in item.servers or ..."
  no_log: true  # Ukryj hasła w logach
```

**Kluczowe parametry modułu `user`**:

| Parametr | Opis |
|----------|------|
| `name` | Nazwa użytkownika |
| `uid` | User ID |
| `groups` | Lista grup (jako string rozdzielony przecinkami) |
| `password` | Zahashowane hasło (SHA512) |
| `create_home` | Czy tworzyć katalog domowy |
| `update_password: on_create` | Ustaw hasło tylko przy tworzeniu |

**Filtr `password_hash`**:

```yaml
password: "{{ user_passwords[item.username] | password_hash('sha512') }}"
```

Konwertuje plaintext hasło na hash SHA512 zgodny z `/etc/shadow`.

### 4.4. Dystrybucja kluczy SSH

`roles/users/tasks/ssh-keys.yml`:

```yaml
- name: Add SSH authorized keys
  ansible.posix.authorized_key:
    user: "{{ item.username }}"
    key: "{{ lookup('file', 'files/ssh-keys/' + item.ssh_key_file) }}"
    state: present
    exclusive: true
    manage_dir: false
  loop: "{{ users }}"
```

**Moduł `authorized_key`**:
- `user` – dla którego użytkownika
- `key` – treść klucza publicznego
- `exclusive: true` – usuń inne klucze (tylko ten jeden dozwolony)
- `manage_dir: false` – nie zarządzaj katalogiem .ssh (robimy to osobno)

**Funkcja `lookup`**:

```yaml
key: "{{ lookup('file', 'files/ssh-keys/' + item.ssh_key_file) }}"
```

Wczytuje zawartość pliku z kluczem publicznym.

---

## 5. Rola ssh – hardening SSH

### 5.1. Kluczowe ustawienia bezpieczeństwa

`roles/ssh/templates/sshd_config.j2`:

```jinja2
# Wyłącz logowanie jako root
PermitRootLogin no

# Włącz uwierzytelnianie kluczem
PubkeyAuthentication yes

# Wyłącz logowanie hasłem
PasswordAuthentication {{ 'yes' if ssh.allow_password else 'no' }}

# Dozwolone grupy
AllowGroups {{ ssh.allowed_groups | join(' ') }}

# Limity bezpieczeństwa
MaxAuthTries {{ ssh.max_auth_tries }}
MaxSessions {{ ssh.max_sessions }}
LoginGraceTime {{ ssh.login_grace_time }}

# Wyłączone funkcje (hardening)
X11Forwarding no
AllowTcpForwarding no
AllowAgentForwarding no
PermitTunnel no
```

### 5.2. Silne algorytmy kryptograficzne

```jinja2
# Tylko silne szyfry
Ciphers chacha20-poly1305@openssh.com,aes256-gcm@openssh.com,aes128-gcm@openssh.com

# Tylko silne MACs
MACs hmac-sha2-512-etm@openssh.com,hmac-sha2-256-etm@openssh.com

# Tylko silne algorytmy wymiany kluczy
KexAlgorithms curve25519-sha256,diffie-hellman-group16-sha512
```

### 5.3. Walidacja konfiguracji

```yaml
- name: Configure SSH daemon
  ansible.builtin.template:
    src: sshd_config.j2
    dest: /etc/ssh/sshd_config
    validate: '/usr/sbin/sshd -t -f %s'  # Walidacja przed zapisem
  notify: Restart sshd
```

Parametr `validate` uruchamia komendę sprawdzającą składnię PRZED zapisaniem pliku. Jeśli walidacja się nie powiedzie, plik nie zostanie nadpisany.

---

## 6. Rola sudo – granularne uprawnienia

### 6.1. Koncepcja sudoers.d

Zamiast edytować główny `/etc/sudoers`, tworzymy osobne pliki w `/etc/sudoers.d/`:

```
/etc/sudoers.d/
├── admin1      # Pełny dostęp
├── admin2      # Ograniczony dostęp
├── dev1        # Docker + restart app
└── dba1        # Tylko MariaDB
```

### 6.2. Szablon sudoers dla użytkownika

`roles/sudo/templates/sudoers_user.j2`:

```jinja2
# Sudo Configuration for {{ item.username }}
# Managed by Ansible

{% if item.sudo_commands == "ALL" %}
# Pełny dostęp sudo
{{ item.username }}    ALL=(ALL)       {% if item.sudo_nopasswd %}NOPASSWD: {% endif %}ALL
{% else %}
# Ograniczony dostęp sudo
{{ item.username }}    ALL=(ALL)       {% if item.sudo_nopasswd %}NOPASSWD: {% endif %}{{ item.sudo_commands }}
{% endif %}
```

**Przykłady wygenerowanych plików**:

`/etc/sudoers.d/admin1`:
```
admin1    ALL=(ALL)       ALL
```

`/etc/sudoers.d/dev1`:
```
dev1    ALL=(ALL)       NOPASSWD: /usr/bin/docker *, /usr/bin/systemctl restart app-*
```

### 6.3. Walidacja sudoers

```yaml
- name: Configure sudo access
  ansible.builtin.template:
    src: sudoers_user.j2
    dest: "/etc/sudoers.d/{{ item.username }}"
    mode: '0440'
    validate: '/usr/sbin/visudo -cf %s'  # KRYTYCZNE!
```

**ZAWSZE** używaj `validate` przy sudoers! Błąd składni może zablokować sudo na serwerze.

---

## 7. Rola password-policy – PAM i polityka haseł

### 7.1. Co to jest PAM?

**PAM (Pluggable Authentication Modules)** to framework uwierzytelniania w Linux. Pozwala konfigurować:
- Wymagania dotyczące haseł (długość, złożoność)
- Blokadę konta po nieudanych próbach
- Historię haseł

### 7.2. Konfiguracja pwquality

`roles/password-policy/templates/pwquality.conf.j2`:

```jinja2
# Minimalna długość hasła
minlen = {{ password_policy.min_length }}

# Wymagane klasy znaków (cyfry, wielkie, małe, specjalne)
minclass = {{ password_policy.min_class }}

# Wymagaj co najmniej jednej cyfry
dcredit = -1

# Wymagaj co najmniej jednej wielkiej litery
ucredit = -1

# Wymagaj co najmniej jednej małej litery
lcredit = -1

# Wymagaj co najmniej jednego znaku specjalnego
ocredit = -1

# Odrzuć hasła zawierające nazwę użytkownika
usercheck = 1
```

### 7.3. Blokada konta (faillock)

`roles/password-policy/templates/faillock.conf.j2`:

```jinja2
# Zablokuj po 5 nieudanych próbach
deny = {{ password_policy.fail_lock.deny }}

# Odblokuj po 15 minutach
unlock_time = {{ password_policy.fail_lock.unlock_time }}

# Okno czasowe dla liczenia prób
fail_interval = {{ password_policy.fail_lock.fail_interval }}
```

### 7.4. Wygasanie haseł

```yaml
- name: Configure password aging in login.defs
  ansible.builtin.lineinfile:
    path: /etc/login.defs
    regexp: "^{{ item.key }}"
    line: "{{ item.key }}\t{{ item.value }}"
  loop:
    - { key: "PASS_MAX_DAYS", value: "90" }   # Max 90 dni
    - { key: "PASS_MIN_DAYS", value: "1" }    # Min 1 dzień
    - { key: "PASS_WARN_AGE", value: "7" }    # Ostrzeżenie 7 dni przed
```

---

## 8. Ansible Vault – bezpieczne hasła

### 8.1. Problem

Hasła użytkowników nie mogą być w plaintext w repozytorium Git.

### 8.2. Rozwiązanie

Ansible Vault szyfruje pliki z wrażliwymi danymi:

```bash
# Tworzenie pliku z hasłem do vault
echo "MojeSuperTajneHaslo123!" > ~/.vault_pass
chmod 600 ~/.vault_pass

# Szyfrowanie pliku
ansible-vault encrypt vault/user-passwords.yml

# Edycja zaszyfrowanego pliku
ansible-vault edit vault/user-passwords.yml

# Podgląd
ansible-vault view vault/user-passwords.yml
```

### 8.3. Struktura pliku z hasłami

`vault/user-passwords.yml` (przed zaszyfrowaniem):

```yaml
user_passwords:
  admin1: "SecureP@ssw0rd1!"
  admin2: "SecureP@ssw0rd2!"
  dev1: "DevP@ssw0rd1!"
```

Po zaszyfrowaniu:

```
$ANSIBLE_VAULT;1.1;AES256
61626364656667686970...
```

### 8.4. Użycie w playbooku

```yaml
- name: User Management
  hosts: production
  vars_files:
    - ../vault/user-passwords.yml  # Automatycznie odszyfrowane
```

W taskach:

```yaml
password: "{{ user_passwords[item.username] | password_hash('sha512') }}"
```

---

## 9. Offboarding – usuwanie użytkowników

### 9.1. Proces offboardingu

```yaml
removed_users:
  - username: former_employee
    state: absent
    remove_home: true
    backup_home: true
```

### 9.2. Co robi playbook offboardingu

1. **Backup katalogu domowego**:
```yaml
- name: Backup home directory
  ansible.builtin.archive:
    path: "/home/{{ item.username }}"
    dest: "/var/backups/users/{{ item.username }}_{{ ansible_date_time.date }}.tar.gz"
```

2. **Zabicie procesów użytkownika**:
```yaml
- name: Kill all processes
  ansible.builtin.shell: pkill -9 -u {{ item.username }}
```

3. **Usunięcie konta**:
```yaml
- name: Remove user account
  ansible.builtin.user:
    name: "{{ item.username }}"
    state: absent
    remove: true
    force: true
```

4. **Usunięcie konfiguracji sudo**:
```yaml
- name: Remove sudoers file
  ansible.builtin.file:
    path: "/etc/sudoers.d/{{ item.username }}"
    state: absent
```

5. **Log audytowy**:
```yaml
- name: Log removal
  ansible.builtin.lineinfile:
    path: /var/log/user_management.log
    line: "{{ ansible_date_time.iso8601 }} - User '{{ item.username }}' removed"
```

---

## 10. Uruchamianie playbooków

### 10.1. Pełne wdrożenie

```bash
cd ansible

# Test połączenia
ansible all -m ping

# Dry-run (sprawdź co się zmieni)
ansible-playbook playbooks/site.yml --check --diff

# Pełne wdrożenie
ansible-playbook playbooks/site.yml
```

### 10.2. Selektywne uruchamianie

```bash
# Tylko użytkownicy
ansible-playbook playbooks/users.yml

# Tylko SSH hardening
ansible-playbook playbooks/ssh-hardening.yml

# Tylko na web serverach
ansible-playbook playbooks/site.yml --limit webservers

# Tylko tagi users
ansible-playbook playbooks/site.yml --tags users
```

### 10.3. Offboarding

```bash
# Usuń wszystkich z listy removed_users
ansible-playbook playbooks/remove-users.yml

# Usuń konkretnego użytkownika
ansible-playbook playbooks/remove-users.yml -e "target_user=fired_employee"
```

---

## 11. Weryfikacja wdrożenia

### 11.1. Sprawdzenie użytkowników

```bash
# Czy użytkownik istnieje
ansible all -m shell -a "id admin1"

# Lista użytkowników z UID > 3000
ansible all -m shell -a "awk -F: '\$3 >= 3000 {print \$1}' /etc/passwd"
```

### 11.2. Sprawdzenie SSH

```bash
# Status sshd
ansible all -m shell -a "systemctl status sshd"

# Kluczowe ustawienia
ansible all -m shell -a "grep -E '^(PermitRootLogin|PasswordAuthentication)' /etc/ssh/sshd_config"

# Test logowania (z maszyny użytkownika)
ssh -i ~/.ssh/admin1_key admin1@10.28.0.201
```

### 11.3. Sprawdzenie sudo

```bash
# Lista uprawnień użytkownika
ansible all -m shell -a "sudo -l -U admin1"

# Zawartość pliku sudoers
ansible all -m shell -a "cat /etc/sudoers.d/admin1"
```

### 11.4. Sprawdzenie polityki haseł

```bash
# Ustawienia pwquality
ansible all -m shell -a "cat /etc/security/pwquality.conf"

# Ustawienia faillock
ansible all -m shell -a "cat /etc/security/faillock.conf"

# Wygasanie hasła użytkownika
ansible all -m shell -a "chage -l admin1"
```

---

## 12. Rozwiązywanie problemów

### 12.1. Użytkownik nie może się zalogować kluczem SSH

```bash
# Na serwerze docelowym
sudo tail -f /var/log/secure

# Sprawdź uprawnienia
ls -la /home/username/.ssh/
# Powinno być: drwx------ .ssh, -rw------- authorized_keys

# Napraw SELinux
sudo restorecon -Rv /home/username/.ssh/

# Sprawdź czy użytkownik jest w dozwolonej grupie
grep AllowGroups /etc/ssh/sshd_config
groups username
```

### 12.2. sudo nie działa

```bash
# Walidacja pliku sudoers
sudo visudo -cf /etc/sudoers.d/username

# Sprawdź uprawnienia
sudo -l -U username

# Sprawdź logi
sudo tail -f /var/log/sudo.log
```

### 12.3. Konto zablokowane (faillock)

```bash
# Sprawdź status blokady
faillock --user username

# Odblokuj konto
sudo faillock --user username --reset
```

---

## 13. Dobre praktyki

### 13.1. Bezpieczeństwo

- **Vault dla haseł** – nigdy plaintext w repo
- **Klucze ED25519** – silniejsze niż RSA
- **Wyłącz logowanie hasłem** – tylko klucze SSH
- **Granularne sudo** – minimum uprawnień
- **Audyt** – loguj wszystkie operacje

### 13.2. Organizacja

- **Single Source of Truth** – jeden plik users.yml
- **Grupy serwerów** – kontroluj dostęp przez `servers`
- **Dokumentacja** – procedury onboarding/offboarding
- **Tagi** – selektywne uruchamianie

### 13.3. Operacje

- **Dry-run przed wdrożeniem** – `--check --diff`
- **Backup przed offboardingiem** – `backup_home: true`
- **Weryfikacja po wdrożeniu** – sprawdź logi i dostęp

---

## 14. Podsumowanie

Ten projekt demonstruje:

1. **Centralne zarządzanie użytkownikami** – jeden plik, wiele serwerów
2. **SSH hardening** – bezpieczna konfiguracja zgodna z CIS Benchmark
3. **Granularne sudo** – principle of least privilege
4. **Polityka haseł** – PAM, pwquality, faillock
5. **Ansible Vault** – bezpieczne przechowywanie haseł
6. **Offboarding** – bezpieczne usuwanie użytkowników

**Kluczowe umiejętności**:
- Moduły: `user`, `group`, `authorized_key`, `template`, `lineinfile`
- Szablony Jinja2 z warunkami i pętlami
- Ansible Vault dla wrażliwych danych
- Walidacja konfiguracji (`validate` w template)
- Kontrola dostępu przez grupy serwerów
