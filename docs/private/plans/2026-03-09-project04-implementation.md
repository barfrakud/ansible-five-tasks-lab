# Plan implementacji: Projekt 04 — Centralne zarządzanie użytkownikami i SSH

**Data:** 2026-03-09
**Status:** Zrealizowany

---

## Co chcę osiągnąć

Zautomatyzować centralne zarządzanie użytkownikami, kluczami SSH, uprawnieniami sudo i polityką haseł na 4 serwerach (node1-4) za pomocą Ansible.

## Po co to robię

- Nauka zarządzania użytkownikami w środowisku multi-server
- Demonstracja umiejętności RBAC (Role-Based Access Control)
- Przygotowanie portfolio — typowe zadanie sysadmina w enterprise

## Stan obecny

Infrastruktura z projektów 00-03 jest gotowa:
- node1 — Web Server (3 strony WWW)
- node2 — Database Server (2 bazy danych)
- node3 — Monitoring (Prometheus, Grafana)
- node4 — Backup Server

## Kroki implementacji

1. **Definicja użytkowników** — centralna baza w `vars/users.yml`
   - 7 użytkowników z różnymi rolami i uprawnieniami
   - Mapowanie użytkowników do serwerów (serwer-based RBAC)

2. **Role Ansible:**
   - `users` — tworzenie kont, grup, katalogów .ssh, dystrybucja kluczy
   - `sudo` — granularne uprawnienia sudo per użytkownik
   - `ssh` — hardening sshd_config (CIS Benchmark)
   - `password-policy` — PAM, pwquality, faillock, password aging

3. **Playbooki:**
   - `site.yml` — master playbook (users + SSH hardening)
   - `users.yml` — tylko zarządzanie użytkownikami
   - `ssh-hardening.yml` — tylko hardening SSH
   - `remove-users.yml` — offboarding z backupem i audytem

4. **Bezpieczeństwo:**
   - Hasła w Ansible Vault
   - SSH key-only authentication
   - AllowGroups w sshd_config
   - Blokada konta po 5 nieudanych próbach (faillock)

## Ryzyka

- Błędna konfiguracja sshd_config może zablokować dostęp SSH
- Nieprawidłowe sudoers mogą uniemożliwić eskalację uprawnień
- SELinux może blokować dostęp do .ssh/authorized_keys

## Kryteria zakończenia

- Użytkownicy tworzeni na odpowiednich serwerach (RBAC)
- Logowanie kluczem SSH działa, logowanie hasłem zablokowane
- sudo działa zgodnie z przypisanymi uprawnieniami
- Polityka haseł jest egzekwowana (PAM)
- Playbook jest idempotentny
