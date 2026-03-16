# Learning Guide: Projekt 04 — Centralne zarządzanie użytkownikami i SSH

## 1. Co robimy i dlaczego

Wyobraź sobie firmę, w której jest kilka serwerów — web, baza danych, monitoring, backup. Każdy zespół potrzebuje dostępu tylko do swoich serwerów. Admin bazy nie powinien grzebać na web serverze, a edytor treści nie powinien mieć sudo. Ten projekt automatyzuje tworzenie kont, dystrybucję kluczy SSH i zarządzanie uprawnieniami na wielu serwerach jednocześnie.

---

## 2. Kluczowe koncepty

### Centralna baza użytkowników
**Analogia:** To jak lista pracowników w dziale HR — jedno źródło prawdy, z którego wynika kto ma jaką kartę dostępu do jakiego budynku.

W pliku `vars/users.yml` definiujemy WSZYSTKICH użytkowników z ich atrybutami: nazwa, UID, grupy, klucz SSH, dozwolone komendy sudo, lista serwerów. Ansible na tej podstawie tworzy konta tylko tam, gdzie powinny istnieć.

### RBAC (Role-Based Access Control)
**Analogia:** W szpitalu lekarz może wejść na oddział, pielęgniarka do dyżurki, ale pacjent tylko do swojego pokoju. Dostęp zależy od roli, nie od osoby.

Każdy użytkownik ma przypisane grupy (`sysadmins`, `webadmins`, `dbadmins` itp.) i listę serwerów. Warunek w Ansible sprawdza: „Czy ten serwer jest na liście serwerów tego użytkownika?"

```yaml
when:
  - >-
    'all' in item.servers or
    (inventory_hostname in groups['webservers'] and 'webservers' in item.servers)
```

### Uwierzytelnianie kluczem SSH
**Analogia:** Klucz publiczny to zamek wstawiony w drzwi. Klucz prywatny to klucz, który masz w kieszeni. Serwer ma zamek (public key w `authorized_keys`), a ty otwierasz go swoim kluczem prywatnym. Nikt nie musi znać hasła.

- Klucz generujesz: `ssh-keygen -t ed25519`
- Klucz publiczny (`.pub`) trafia na serwer do `~/.ssh/authorized_keys`
- Klucz prywatny zostaje u użytkownika — NIGDY nie wysyłasz go na serwer

### Hardening SSH (sshd_config)
**Analogia:** To jak zabezpieczenie drzwi wejściowych — wyłączasz dzwonek (password auth), montujesz kamerę (logi VERBOSE), ograniczasz kto może wejść (AllowGroups), ustawiasz max prób (MaxAuthTries).

Kluczowe ustawienia hardeningu:
- `PermitRootLogin no` — root nie może się logować bezpośrednio
- `PasswordAuthentication no` — tylko klucze SSH
- `AllowGroups sysadmins webadmins ...` — tylko określone grupy
- `MaxAuthTries 3` — max 3 próby logowania
- Silne algorytmy kryptograficzne (chacha20, aes256-gcm)

### sudo i Principle of Least Privilege
**Analogia:** W restauracji kelner może obsłużyć klienta, ale nie może wejść do sejfu. Szef kuchni może zarządzać kuchnią, ale nie kasą. Każdy dostaje dokładnie tyle uprawnień, ile potrzebuje.

Każdy użytkownik ma plik w `/etc/sudoers.d/username` z precyzyjnie określonymi komendami:
- `sysadmin` → ALL (pełny dostęp)
- `webmaster` → restart httpd, php-fpm
- `dba` → mysql, mysqldump, mariadb
- `content_editor` → brak sudo (tylko edycja plików przez grupę)

### PAM (Pluggable Authentication Modules)
**Analogia:** PAM to system bramek bezpieczeństwa na lotnisku. Każda bramka sprawdza coś innego: jedna sprawdza bilet (hasło), druga czy nie jesteś na liście zabronionych (faillock), trzecia czy bagaż spełnia normy (pwquality).

Trzy warstwy:
1. **pwquality** — minimalna długość hasła, wymagane klasy znaków
2. **password aging** — hasło wygasa co 90 dni, ostrzeżenie 7 dni wcześniej
3. **faillock** — blokada konta po 5 nieudanych próbach na 15 minut

### Ansible Vault
**Analogia:** Vault to sejf na hasła. Plik z hasłami jest zaszyfrowany AES-256. Ansible odszyfrowuje go w locie podczas uruchamiania playbooka.

```bash
ansible-vault encrypt vault/user-passwords.yml   # szyfrowanie
ansible-vault edit vault/user-passwords.yml       # edycja
ansible-playbook site.yml --vault-password-file ~/.vault_pass  # użycie
```

---

## 3. Co się dzieje krok po kroku

Po uruchomieniu `ansible-playbook playbooks/site.yml`:

1. **Ansible łączy się** z node1-4 po SSH (jako user `ansible`)
2. **Zbiera fakty** — OS, wersja, SELinux, usługi
3. **Tworzy grupy systemowe** — sysadmins (GID 2000), webadmins (2001), itp.
4. **Dla każdego użytkownika sprawdza warunek** — „Czy ten user powinien być na tym serwerze?"
   - `sysadmin` ma `servers: [all]` → tworzony wszędzie
   - `webmaster` ma `servers: [webservers]` → tworzony tylko na node1
5. **Tworzy konto** — `useradd` z UID, grupami, hasłem (hashowanym SHA512)
6. **Tworzy `.ssh/authorized_keys`** — wgrywa klucz publiczny
7. **Przywraca kontekst SELinux** — `restorecon -Rv /home/user/.ssh`
8. **Konfiguruje sudo** — tworzy `/etc/sudoers.d/username` z walidacją `visudo -cf`
9. **Konfiguruje PAM** — pwquality.conf, faillock.conf, login.defs
10. **Wdraża sshd_config** — hardened, z walidacją `sshd -t -f`
11. **Restartuje sshd** — handler uruchamiany po zmianie konfiguracji

---

## 4. Oczekiwany wynik

Po pomyślnym uruchomieniu:
- `ansible production -m shell -a "id sysadmin"` → użytkownik istnieje na wszystkich nodach
- `ansible webservers -m shell -a "id webmaster"` → istnieje na node1
- `ansible dbservers -m shell -a "id webmaster"` → NIE istnieje na node2
- `ssh -i ~/.ssh/sysadmin_key sysadmin@node1` → logowanie działa
- `ssh -o PasswordAuthentication=yes sysadmin@node1` → Permission denied
- Drugie uruchomienie playbooka → `changed=0` (idempotentność)

---

## 5. Dlaczego to ważne w produkcji

- **Compliance** — audytorzy wymagają centralnego zarządzania dostępem (SOX, PCI-DSS, ISO 27001)
- **Bezpieczeństwo** — principle of least privilege zmniejsza powierzchnię ataku
- **Offboarding** — odchodzący pracownik traci dostęp na WSZYSTKICH serwerach jednym poleceniem
- **Audytowalność** — każda operacja logowana do `/var/log/user_management.log` i `/var/log/sudo.log`
- **Skalowalność** — dodanie nowego serwera = dodanie go do inventory, Ansible zrobi resztę

---

## 6. Co musisz umieć wytłumaczyć

1. Jak działa uwierzytelnianie kluczem SSH? (klucz publiczny vs prywatny, authorized_keys)
2. Czym jest PAM i jakie moduły używasz? (pam_pwquality, pam_faillock, pam_pwhistory)
3. Jak działa sudo i dlaczego nie dajemy wszystkim ALL? (principle of least privilege)
4. Jak Ansible decyduje, na którym serwerze utworzyć użytkownika? (warunki when + groups)
5. Co to jest idempotentność i dlaczego jest ważna? (wielokrotne uruchomienie = ten sam efekt)
6. Jak bezpiecznie przechowujesz hasła w Ansible? (Vault, AES-256)
7. Co to jest offboarding i jak go zautomatyzowałeś? (backup → kill → remove → audit log)
8. Jakie ustawienia SSH hardeningu wdrożyłeś i dlaczego? (CIS Benchmark)
9. Co to jest faillock i jak chroni przed brute-force? (blokada po N próbach)
10. Jak walidacja `visudo -cf` chroni przed błędami w sudoers?

---

## 7. Najczęstsze błędy

1. **Zapomnienie o SELinux** — po skopiowaniu `authorized_keys` trzeba `restorecon`, inaczej SSH nie odczyta pliku
2. **Brak walidacji sudoers** — literówka w `/etc/sudoers` może zablokować sudo dla WSZYSTKICH. Zawsze `validate: visudo -cf %s`
3. **Hardcoded hasła w playbooku** — zawsze Ansible Vault, nigdy plaintext
4. **Za szerokie sudo** — dawanie ALL zamiast konkretnych komend. W audycie to red flag
5. **AllowGroups bez potrzebnych grup** — jeśli dodasz użytkownika do grupy `content_editors` ale nie dodasz tej grupy do `AllowGroups` w sshd_config, użytkownik nie zaloguje się po SSH
6. **Brak `no_log: true`** przy operacjach z hasłami — hasła pojawią się w logach Ansible
7. **Brak testu po zmianie sshd_config** — zawsze `sshd -t` przed restartem, inaczej możesz się zablokować
