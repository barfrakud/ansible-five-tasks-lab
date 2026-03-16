# Procedura Offboardingu Użytkownika

## Przegląd

Ten dokument opisuje proces usuwania użytkownika z infrastruktury (offboarding). Procedura jest krytyczna dla bezpieczeństwa i musi być wykonana natychmiast po zakończeniu współpracy z pracownikiem.

---

## ⚠️ WAŻNE - Natychmiastowe działania

Gdy pracownik odchodzi z firmy, **natychmiast** wykonaj:

1. Zablokuj dostęp SSH
2. Zabij aktywne sesje
3. Zmień hasła do współdzielonych zasobów (jeśli dotyczy)

---

## Procedura standardowa

### Krok 1: Dodanie użytkownika do listy offboardingu

Edytuj `ansible/vars/users.yml`:

```yaml
removed_users:
  - username: departing_user
    state: absent
    remove_home: true      # Usuń katalog domowy
    backup_home: true      # Zrób backup przed usunięciem
```

### Krok 2: Wykonanie offboardingu

```bash
cd ansible

# Dry-run (sprawdzenie co zostanie usunięte)
ansible-playbook playbooks/remove-users.yml --check --diff

# Wykonanie offboardingu
ansible-playbook playbooks/remove-users.yml
```

### Krok 3: Usunięcie z definicji użytkowników

Po pomyślnym offboardingu, usuń użytkownika z sekcji `users` w `vars/users.yml` i z `vault/user-passwords.yml`.

---

## Offboarding natychmiastowy (pojedynczy użytkownik)

Jeśli musisz natychmiast usunąć konkretnego użytkownika:

```bash
# Usuń użytkownika "fired_employee" ze wszystkich serwerów
ansible-playbook playbooks/remove-users.yml -e "target_user=fired_employee"

# Bez potwierdzenia (automatyzacja)
ansible-playbook playbooks/remove-users.yml -e "target_user=fired_employee" -e "confirm_removal=false"
```

---

## Co robi playbook offboardingu

1. **Backup katalogu domowego** (jeśli `backup_home: true`)
   - Lokalizacja: `/var/backups/users/<username>_<hostname>_<date>.tar.gz`

2. **Zabicie wszystkich procesów użytkownika**
   - `pkill -9 -u username`

3. **Usunięcie crontabów**
   - `/var/spool/cron/<username>`

4. **Usunięcie poczty**
   - `/var/spool/mail/<username>`

5. **Usunięcie konfiguracji sudo**
   - `/etc/sudoers.d/<username>`

6. **Usunięcie konta użytkownika**
   - Wraz z katalogiem domowym (jeśli `remove_home: true`)

7. **Zapis do logu audytowego**
   - `/var/log/user_management.log`

---

## Weryfikacja offboardingu

```bash
# Sprawdź czy użytkownik został usunięty
ansible all -m shell -a "id departing_user 2>&1 || echo 'User removed'"

# Sprawdź czy nie ma aktywnych sesji
ansible all -m shell -a "who | grep departing_user || echo 'No active sessions'"

# Sprawdź czy katalog domowy został usunięty
ansible all -m shell -a "ls -la /home/departing_user 2>&1 || echo 'Home directory removed'"

# Sprawdź log audytowy
ansible all -m shell -a "grep departing_user /var/log/user_management.log"
```

---

## Checklist offboardingu

### Przed offboardingiem
- [ ] Potwierdzenie od HR/managera o zakończeniu współpracy
- [ ] Sprawdzenie czy użytkownik ma krytyczne procesy/zadania
- [ ] Poinformowanie zespołu o planowanym offboardingu

### Podczas offboardingu
- [ ] Backup katalogu domowego utworzony
- [ ] Wszystkie sesje użytkownika zakończone
- [ ] Konto użytkownika usunięte
- [ ] Konfiguracja sudo usunięta
- [ ] Wpis w logu audytowym

### Po offboardingu
- [ ] Użytkownik usunięty z `vars/users.yml`
- [ ] Hasło usunięte z `vault/user-passwords.yml`
- [ ] Klucz SSH usunięty z `files/ssh-keys/`
- [ ] Weryfikacja na wszystkich serwerach
- [ ] Dokumentacja zaktualizowana

---

## Przechowywanie backupów

Backupy katalogów domowych są przechowywane w `/var/backups/users/` na każdym serwerze.

**Polityka retencji:**
- Backupy przechowywane przez 90 dni
- Po 90 dniach - usunięcie lub archiwizacja zgodnie z polityką firmy

```bash
# Czyszczenie starych backupów (starszych niż 90 dni)
find /var/backups/users -name "*.tar.gz" -mtime +90 -delete
```

---

## Sytuacje specjalne

### Natychmiastowe zwolnienie (security incident)

```bash
# 1. Natychmiast zablokuj dostęp SSH na wszystkich serwerach
ansible all -m shell -a "usermod -L suspicious_user && pkill -9 -u suspicious_user"

# 2. Wykonaj pełny offboarding
ansible-playbook playbooks/remove-users.yml -e "target_user=suspicious_user" -e "confirm_removal=false"

# 3. Sprawdź logi pod kątem podejrzanej aktywności
ansible all -m shell -a "grep suspicious_user /var/log/secure | tail -50"
```

### Użytkownik z aktywnymi zadaniami cron

Przed usunięciem sprawdź crontab:

```bash
ansible all -m shell -a "crontab -l -u departing_user 2>/dev/null || echo 'No crontab'"
```

Jeśli są krytyczne zadania, przenieś je na inne konto przed offboardingiem.

---

## Audyt i compliance

Wszystkie operacje offboardingu są logowane w:
- `/var/log/user_management.log` - lokalny log na każdym serwerze
- `/var/log/sudo.log` - operacje sudo wykonane przez Ansible

Przykładowy wpis w logu:
```
2024-01-15T10:30:00+01:00 - OFFBOARDING: User 'departing_user' removed from node1 by Ansible (backup: true)
```

---

## Kontakt

W przypadku pilnych sytuacji związanych z bezpieczeństwem:
- IT Security: security@company.com
- Telefon alarmowy: +48 XXX XXX XXX
