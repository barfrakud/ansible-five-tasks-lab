# Procedura Onboardingu Użytkownika

## Przegląd

Ten dokument opisuje proces dodawania nowego użytkownika do infrastruktury zarządzanej przez Ansible.

---

## Wymagania wstępne

- Dostęp do repozytorium Ansible
- Klucz publiczny SSH nowego użytkownika
- Informacje o użytkowniku (imię, nazwisko, rola, serwery)
- Hasło początkowe (zostanie zaszyfrowane w Vault)

---

## Procedura krok po kroku

### Krok 1: Przygotowanie klucza SSH

Nowy użytkownik powinien wygenerować parę kluczy SSH na swojej stacji roboczej:

```bash
# Generowanie klucza ED25519 (zalecane)
ssh-keygen -t ed25519 -C "user@company.com" -f ~/.ssh/company_key

# Lub RSA 4096-bit (alternatywa)
ssh-keygen -t rsa -b 4096 -C "user@company.com" -f ~/.ssh/company_key
```

Użytkownik przesyła **tylko klucz publiczny** (`~/.ssh/company_key.pub`) do administratora.

### Krok 2: Dodanie klucza publicznego do projektu

Skopiuj klucz publiczny do katalogu `ansible/files/ssh-keys/`:

```bash
# Przykład dla użytkownika "newuser"
cp /path/to/newuser.pub ansible/files/ssh-keys/newuser.pub
```

### Krok 3: Dodanie użytkownika do definicji

Edytuj plik `ansible/vars/users.yml` i dodaj nowego użytkownika:

```yaml
users:
  # ... istniejący użytkownicy ...
  
  - username: newuser
    comment: "Imię Nazwisko - Stanowisko"
    uid: 3006                    # Unikalny UID
    groups:
      - developers               # Grupa podstawowa
    shell: /bin/bash
    ssh_key_file: newuser.pub    # Nazwa pliku z kluczem
    sudo_commands: ""            # Puste = brak sudo
    state: present
    servers:
      - webservers               # Lista serwerów/grup
      - monitoring
```

### Krok 4: Dodanie hasła do Vault

```bash
# Edycja zaszyfrowanego pliku z hasłami
ansible-vault edit ansible/vault/user-passwords.yml
```

Dodaj hasło:

```yaml
user_passwords:
  # ... istniejące hasła ...
  newuser: "TymczasoweHaslo123!"
```

### Krok 5: Wdrożenie zmian

```bash
cd ansible

# Dry-run (sprawdzenie zmian)
ansible-playbook playbooks/users.yml --check --diff

# Wdrożenie
ansible-playbook playbooks/users.yml

# Lub tylko na konkretnych serwerach
ansible-playbook playbooks/users.yml --limit webservers
```

### Krok 6: Weryfikacja

```bash
# Sprawdzenie czy użytkownik został utworzony
ansible all -m shell -a "id newuser"

# Sprawdzenie klucza SSH
ansible all -m shell -a "cat /home/newuser/.ssh/authorized_keys"

# Test logowania (z maszyny użytkownika)
ssh -i ~/.ssh/company_key newuser@server_ip
```

---

## Poziomy dostępu

### Administrator (pełny dostęp)

```yaml
- username: admin_user
  groups:
    - sysadmins
    - wheel
  sudo_commands: "ALL"
  sudo_nopasswd: false
  servers:
    - all
```

### Administrator ograniczony

```yaml
- username: junior_admin
  groups:
    - sysadmins
  sudo_commands: "/usr/bin/systemctl restart *, /usr/bin/journalctl *"
  sudo_nopasswd: false
  servers:
    - all
```

### Deweloper

```yaml
- username: developer
  groups:
    - developers
  sudo_commands: "/usr/bin/docker *, /usr/bin/systemctl restart app-*"
  sudo_nopasswd: true
  servers:
    - webservers
    - monitoring
```

### Użytkownik tylko do odczytu

```yaml
- username: readonly_user
  groups:
    - developers
  sudo_commands: ""
  servers:
    - webservers
```

---

## Checklist onboardingu

- [ ] Klucz publiczny SSH otrzymany od użytkownika
- [ ] Klucz dodany do `ansible/files/ssh-keys/`
- [ ] Użytkownik dodany do `ansible/vars/users.yml`
- [ ] Hasło dodane do `ansible/vault/user-passwords.yml`
- [ ] Dry-run wykonany bez błędów
- [ ] Playbook wdrożony
- [ ] Użytkownik może się zalogować kluczem SSH
- [ ] Uprawnienia sudo działają zgodnie z oczekiwaniami
- [ ] Użytkownik poinformowany o polityce bezpieczeństwa

---

## Rozwiązywanie problemów

### Użytkownik nie może się zalogować

```bash
# Na serwerze docelowym
sudo tail -f /var/log/secure

# Sprawdź uprawnienia
ls -la /home/username/.ssh/
# Powinno być: drwx------ .ssh, -rw------- authorized_keys

# Napraw SELinux
sudo restorecon -Rv /home/username/.ssh/
```

### Błąd "Permission denied (publickey)"

1. Sprawdź czy klucz jest poprawny w `authorized_keys`
2. Sprawdź uprawnienia katalogów (700 dla .ssh, 600 dla authorized_keys)
3. Sprawdź czy użytkownik jest w dozwolonej grupie SSH (`AllowGroups` w sshd_config)

---

## Kontakt

W przypadku problemów skontaktuj się z zespołem IT Security.
