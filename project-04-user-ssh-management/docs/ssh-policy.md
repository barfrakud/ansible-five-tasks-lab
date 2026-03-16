# Polityka Bezpieczeństwa SSH

## Przegląd

Ten dokument opisuje politykę bezpieczeństwa SSH wdrożoną w infrastrukturze. Wszystkie serwery są skonfigurowane zgodnie z najlepszymi praktykami bezpieczeństwa i wymogami compliance.

---

## Główne zasady

### 1. Uwierzytelnianie tylko kluczem SSH

- **Logowanie hasłem jest WYŁĄCZONE**
- Każdy użytkownik musi posiadać parę kluczy SSH
- Klucze muszą być chronione hasłem (passphrase)
- Zalecany typ klucza: ED25519 lub RSA 4096-bit

### 2. Brak logowania jako root

- `PermitRootLogin no`
- Wszystkie operacje administracyjne przez sudo
- Każda operacja sudo jest logowana

### 3. Ograniczony dostęp grupowy

- Tylko członkowie grup `sysadmins` i `developers` mogą się logować
- Dostęp jest kontrolowany przez `AllowGroups` w sshd_config

---

## Konfiguracja SSH (sshd_config)

### Ustawienia uwierzytelniania

| Parametr | Wartość | Opis |
|----------|---------|------|
| `PermitRootLogin` | no | Brak logowania jako root |
| `PubkeyAuthentication` | yes | Uwierzytelnianie kluczem |
| `PasswordAuthentication` | no | Brak logowania hasłem |
| `PermitEmptyPasswords` | no | Brak pustych haseł |
| `ChallengeResponseAuthentication` | no | Wyłączone |

### Ograniczenia sesji

| Parametr | Wartość | Opis |
|----------|---------|------|
| `MaxAuthTries` | 3 | Max prób logowania |
| `MaxSessions` | 5 | Max sesji na połączenie |
| `LoginGraceTime` | 60 | Czas na logowanie (sekundy) |
| `ClientAliveInterval` | 300 | Keep-alive (5 minut) |
| `ClientAliveCountMax` | 2 | Max nieodpowiedzi keep-alive |

### Wyłączone funkcje (hardening)

| Parametr | Wartość | Powód |
|----------|---------|-------|
| `X11Forwarding` | no | Nieużywane, potencjalne ryzyko |
| `AllowTcpForwarding` | no | Zapobieganie tunelowaniu |
| `AllowAgentForwarding` | no | Ograniczenie propagacji kluczy |
| `PermitTunnel` | no | Brak VPN przez SSH |

### Silne algorytmy kryptograficzne

```
Ciphers: chacha20-poly1305@openssh.com,aes256-gcm@openssh.com,aes128-gcm@openssh.com
MACs: hmac-sha2-512-etm@openssh.com,hmac-sha2-256-etm@openssh.com
KexAlgorithms: curve25519-sha256,diffie-hellman-group16-sha512
```

---

## Wymagania dla kluczy SSH

### Generowanie klucza

```bash
# Zalecane: ED25519
ssh-keygen -t ed25519 -C "user@company.com" -f ~/.ssh/company_key

# Alternatywa: RSA 4096-bit
ssh-keygen -t rsa -b 4096 -C "user@company.com" -f ~/.ssh/company_key
```

### Wymagania

1. **Typ klucza**: ED25519 (preferowany) lub RSA 4096-bit
2. **Passphrase**: WYMAGANE - klucz musi być chroniony hasłem
3. **Przechowywanie**: Klucz prywatny tylko na stacji roboczej użytkownika
4. **Backup**: Klucz prywatny powinien mieć bezpieczny backup

### Zabronione

- Klucze RSA krótsze niż 4096 bitów
- Klucze DSA (przestarzałe)
- Klucze bez passphrase
- Współdzielenie kluczy prywatnych

---

## Logowanie i audyt

### Poziom logowania

```
SyslogFacility AUTH
LogLevel VERBOSE
```

### Lokalizacja logów

- `/var/log/secure` - główny log SSH
- `/var/log/sudo.log` - operacje sudo
- `/var/log/user_management.log` - zarządzanie użytkownikami

### Monitorowane zdarzenia

- Udane i nieudane próby logowania
- Zmiany konfiguracji SSH
- Operacje sudo
- Tworzenie/usuwanie użytkowników

---

## Banner SSH

Każdy serwer wyświetla banner prawny przed logowaniem:

```
================================================================================
                         AUTHORIZED ACCESS ONLY
================================================================================

This system is the property of [Company Name].

Unauthorized access to this system is prohibited and will be prosecuted to the
full extent of the law. By accessing this system, you consent to monitoring
and recording of all activities.

All connections are logged and monitored. Disconnect immediately if you are
not an authorized user.

================================================================================
```

---

## Polityka haseł (dla kont systemowych)

Nawet przy wyłączonym logowaniu hasłem, konta mają hasła dla:
- Operacji sudo (jeśli wymagane)
- Dostępu konsolowego (emergency)

### Wymagania hasła

| Parametr | Wartość |
|----------|---------|
| Minimalna długość | 12 znaków |
| Wymagane klasy znaków | 3 z 4 (cyfry, wielkie, małe, specjalne) |
| Maksymalny wiek | 90 dni |
| Historia haseł | 5 ostatnich |
| Blokada po nieudanych próbach | 5 prób / 15 minut |

---

## Blokada konta (faillock)

Po 5 nieudanych próbach logowania:
- Konto jest blokowane na 15 minut
- Zdarzenie jest logowane
- Administrator może odblokować ręcznie:

```bash
# Sprawdzenie statusu blokady
faillock --user username

# Odblokowanie konta
faillock --user username --reset
```

---

## Procedury awaryjne

### Utrata klucza SSH

1. Natychmiast zgłoś do IT Security
2. Administrator usunie stary klucz ze wszystkich serwerów
3. Wygeneruj nową parę kluczy
4. Prześlij nowy klucz publiczny do administratora

### Kompromitacja klucza

1. **NATYCHMIAST** zgłoś do IT Security
2. Administrator zablokuje dostęp
3. Przegląd logów pod kątem nieautoryzowanego dostępu
4. Wygenerowanie nowych kluczy
5. Raport incydentu

### Dostęp awaryjny (bez klucza SSH)

W sytuacjach awaryjnych administrator może:
1. Tymczasowo włączyć logowanie hasłem
2. Użyć konsoli (KVM/IPMI)
3. Użyć konta serwisowego

---

## Compliance

Ta konfiguracja jest zgodna z:
- **CIS Benchmark for RHEL 9** - Level 1 Server
- **NIST SP 800-53** - Access Control (AC)
- **PCI DSS** - Requirement 2.2, 8.2

---

## Weryfikacja konfiguracji

```bash
# Sprawdź status SSH
systemctl status sshd

# Sprawdź konfigurację
sshd -T | grep -E "permitrootlogin|passwordauthentication|pubkeyauthentication"

# Test połączenia
ssh -v user@server

# Sprawdź logi
sudo tail -f /var/log/secure
```

---

## Kontakt

- **IT Security**: security@company.com
- **Helpdesk IT**: helpdesk@company.com
- **Telefon alarmowy**: +48 XXX XXX XXX
