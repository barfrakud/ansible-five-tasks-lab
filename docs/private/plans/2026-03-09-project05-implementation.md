# Plan implementacji: Projekt 05 — Security Hardening & SOC

**Data:** 2026-03-09
**Status:** Zrealizowany

---

## Co chcę osiągnąć

Wdrożyć kompleksowy system bezpieczeństwa z dedykowanym Security Server (node5), compliance scanning (OpenSCAP, Lynis), SIEM (Loki + Promtail), hardening systemowy (kernel, firewall, SSH, auditd, AIDE, fail2ban) oraz procedury reagowania na incydenty.

## Po co to robię

- Nauka security operations w środowisku enterprise
- Demonstracja kompetencji cyberbezpieczeństwa (CIS Benchmark, NIST SP 800-53)
- Przygotowanie do certyfikacji (RHCSA, Security+, CySA+)
- Portfolio — pokazanie podejścia Defense in Depth

## Stan obecny

Infrastruktura z projektów 00-04 jest gotowa. Użytkownicy i SSH hardening z projektu 04 stanowią bazę.

## Kroki implementacji (6 faz)

### Faza 0: Security Server (node5)
- Provisioning dedykowanego serwera bezpieczeństwa
- Instalacja Loki SIEM

### Faza 1: Agenty
- Promtail na node1-4 (wysyłanie logów do Loki)

### Faza 2: Compliance Tools
- OpenSCAP na wszystkich nodach (CIS Benchmark, NIST)
- Lynis na wszystkich nodach (hardening index)

### Faza 3: Hardening
- Kernel hardening (sysctl, ASLR, module blacklist)
- Firewall per serwer (firewalld z rich rules)
- SSH hardening (CIS compliant)

### Faza 4: Detection
- auditd (system auditing, CIS rules)
- AIDE (file integrity monitoring)
- fail2ban (intrusion prevention)

### Faza 5: Weryfikacja
- Skan OpenSCAP PO hardening (porównanie before/after)
- Skan Lynis PO hardening

## Ryzyka

- Hardening może zepsuć działające usługi (Apache, MariaDB, Prometheus)
- Firewall rules mogą zablokować komunikację między nodami
- SELinux w enforcing mode może blokować nowe usługi
- Loki/Promtail wymaga dostępu do internetu przy instalacji

## Kryteria zakończenia

- Security Server (node5) działa z Loki SIEM
- Promtail wysyła logi z node1-4 do Loki
- OpenSCAP i Lynis zainstalowane i dają raporty
- Kernel hardening, firewall, auditd, AIDE, fail2ban skonfigurowane
- Playbooki są idempotentne
