# Security Policy

## 1. Cel dokumentu

Ten dokument definiuje politykę bezpieczeństwa dla infrastruktury zarządzanej przez Project 05 - Security Hardening & SOC.

## 2. Zakres

Polityka obejmuje:
- node1 (Web Server)
- node2 (Database Server)
- node3 (Monitoring Server)
- node4 (Backup Server)
- node5 (Security Server)

## 3. Standardy zgodności

### 3.1 CIS Benchmark
- Wszystkie serwery muszą osiągnąć minimum **90%** zgodności z CIS Benchmark Level 1
- Skanowanie OpenSCAP wykonywane cotygodniowo

### 3.2 NIST SP 800-53
- Kontrole zgodne z NIST SP 800-53 Rev. 5
- Mapowanie kontroli do implementacji w projekcie

### 3.3 Lynis Hardening Index
- Cel minimalny: **75/100**
- Cel optymalny: **85/100**

## 4. Kontrola dostępu

### 4.1 Uwierzytelnianie
- **SSH**: Tylko klucze publiczne, hasła wyłączone
- **Root login**: Wyłączony
- **Dozwolone grupy**: wheel, sysadmins, ansible

### 4.2 Polityka haseł
- Minimalna długość: 14 znaków
- Wymagane klasy znaków: 4 (wielkie, małe, cyfry, specjalne)
- Blokada konta: po 5 nieudanych próbach
- Czas blokady: 15 minut

### 4.3 Sudo
- Wszystkie komendy sudo są logowane
- Granularne uprawnienia per użytkownik
- Brak NOPASSWD dla krytycznych komend

## 5. Ochrona sieci

### 5.1 Firewall
- Domyślna polityka: DENY
- Otwarte tylko niezbędne porty
- Rich rules dla ograniczenia dostępu per IP

### 5.2 Segmentacja
- Web server: dostęp HTTP/HTTPS z zewnątrz
- Database: dostęp tylko z web server
- Monitoring: dostęp tylko z sieci lab
- Backup: dostęp tylko z control node

## 6. Monitorowanie i audyt

### 6.1 Logi
- Centralizacja w Loki (node5)
- Retencja: 30 dni
- Monitorowane: /var/log/secure, audit.log, messages

### 6.2 Auditd
- Monitorowanie zmian w /etc/passwd, /etc/shadow
- Logowanie użycia sudo
- Monitorowanie ładowania modułów kernela

### 6.3 AIDE
- Codzienna weryfikacja integralności plików
- Alerty przy wykryciu zmian

### 6.4 fail2ban
- Automatyczne blokowanie po 3 nieudanych próbach SSH
- Ban time: 1 godzina

## 7. Reagowanie na incydenty

Patrz: [incident-response-plan.md](incident-response-plan.md)

## 8. Przegląd i aktualizacja

- Polityka przeglądana kwartalnie
- Aktualizacja po każdym incydencie bezpieczeństwa
- Wersjonowanie w Git
