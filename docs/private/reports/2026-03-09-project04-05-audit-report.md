# Raport: Audyt i naprawa projektów 04 i 05

**Data:** 2026-03-09
**Narzędzie:** Windsurf / Cascade
**Status:** Zakończony

---

## Co zostało wykonane

Przeprowadzono pełny audyt kodu Ansible dla projektów 04 (User & SSH Management) i 05 (Security Hardening & SOC). Zidentyfikowano i naprawiono błędy krytyczne, które uniemożliwiałyby uruchomienie playbooków.

---

## Projekt 04 — Znalezione i naprawione błędy

### 1. Niezgodność plików kluczy SSH (KRYTYCZNY)
- **Problem:** `vars/users.yml` referencjonował pliki `sysadmin.pub`, `webmaster.pub`, `dba.pub` itd., ale w `files/ssh-keys/` istniały pliki `admin1.pub`, `admin2.pub`, `dev1.pub`, `dev2.pub`, `dba1.pub`
- **Naprawa:** Utworzono 7 prawidłowych plików kluczy SSH (placeholder) z poprawnymi nazwami

### 2. Niezgodność haseł w Vault (KRYTYCZNY)
- **Problem:** `vault/user-passwords.yml` zawierał klucze `admin1/admin2/dev1/dev2/dba1`, ale użytkownicy to `sysadmin/webmaster/dba/monitoring_admin/backup_operator/content_editor/junior_admin`
- **Naprawa:** Zaktualizowano klucze w vault do prawidłowych nazw użytkowników

### 3. Błędne warunki grup serwerów (KRYTYCZNY)
- **Problem:** Warunki w `create.yml`, `ssh-keys.yml`, `aging.yml`, `sudo/configure.yml` sprawdzały grupę `appservers` (nie istnieje w inventory) zamiast `monitoring` i `backup`
- **Naprawa:** Zamieniono `appservers` na `monitoring` + `backup` we wszystkich plikach
- **Pliki:** 4 pliki, ~12 zmian

### 4. Niekompletne grupy systemowe (KRYTYCZNY)
- **Problem:** `all.yml` definiował tylko 3 grupy (`sysadmins`, `developers`, `dbadmins`), ale `vars/users.yml` używał 6 grup. Grupa `developers` nie była używana nigdzie
- **Naprawa:** Zaktualizowano `user_groups` do 6 grup: `sysadmins`, `webadmins`, `dbadmins`, `monitoring`, `backup_operators`, `content_editors`

### 5. SSH AllowGroups zbyt restrykcyjne
- **Problem:** Tylko `sysadmins` i `developers` miały dostęp SSH, co blokowało logowanie dla `content_editor`, `webmaster` (grupa `webadmins`), itp.
- **Naprawa:** Dodano wszystkie 6 grup do `ssh.allowed_groups`

### 6. Zdeprecjonowane dyrektywy SSH (RHEL 9)
- **Problem:** `UsePrivilegeSeparation sandbox` (usunięte w OpenSSH 7.5+) i `ChallengeResponseAuthentication` (zastąpione przez `KbdInteractiveAuthentication`) — spowodowałyby błąd walidacji `sshd -t`
- **Naprawa:** Usunięto `UsePrivilegeSeparation`, zamieniono `ChallengeResponseAuthentication` na `KbdInteractiveAuthentication`, zmieniono `Compression delayed` na `Compression no`

### 7. Błędna kolejność w remove.yml
- **Problem:** Próba backupu katalogu domowego PRZED utworzeniem katalogu `/var/backups/users`
- **Naprawa:** Przeniesiono tworzenie katalogu przed backup

---

## Projekt 05 — Znalezione i naprawione błędy

### 1. Zdeprecjonowane dyrektywy SSH (RHEL 9)
- **Problem:** `Protocol 2` (jedyna opcja od OpenSSH 7.6), `UsePrivilegeSeparation sandbox`, `ChallengeResponseAuthentication no`
- **Naprawa:** Usunięto `Protocol 2`, `UsePrivilegeSeparation`, zamieniono na `KbdInteractiveAuthentication`

### 2. Zdeprecjonowany parametr w ansible.cfg
- **Problem:** `callback_whitelist` jest zdeprecjonowany w nowszych wersjach Ansible
- **Naprawa:** Zamieniono na `callbacks_enabled`

---

## Co działa poprawnie (nie wymagało zmian)

### Projekt 04:
- Struktura ról (users, ssh, sudo, password-policy) — poprawna
- Szablony Jinja2 (sudoers.j2, pwquality.conf.j2, faillock.conf.j2) — poprawne
- Inventory z grupami logicznymi — poprawny
- Playbooki (site.yml, users.yml, ssh-hardening.yml, remove-users.yml) — poprawne
- Handlery SSH — poprawne

### Projekt 05:
- Architektura z dedykowanym Security Server (node5) — poprawna
- Wszystkie role (loki, promtail, openscap, lynis, kernel-hardening, firewalld, auditd, aide, fail2ban, security-server) — poprawne
- Inventory z grupami funkcjonalnymi — poprawny
- Group vars per serwer (firewall rules, SELinux booleans, AIDE paths) — poprawne
- Szablony konfiguracji (Loki, Promtail, auditd rules, AIDE conf) — poprawne
- Fazowy master playbook (site.yml) — poprawny

---

## Dalsze kroki

1. **Przed uruchomieniem:** Wygenerować prawdziwe klucze SSH i zaszyfrować vault
2. **Projekt 04:** Uruchomić `ansible-playbook playbooks/site.yml --check --diff`
3. **Projekt 05:** Provisioning node5, potem kolejne fazy
4. **Dokumentacja:** Stworzyć learning guides i dokumentację publiczną
