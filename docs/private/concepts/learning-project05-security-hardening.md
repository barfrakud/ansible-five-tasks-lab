# Learning Guide: Projekt 05 — Security Hardening & SOC

## 1. Co robimy i dlaczego

Wyobraź sobie, że firma ma już działającą infrastrukturę — strony WWW, bazy danych, monitoring, backup. Teraz przychodzi zespół bezpieczeństwa i mówi: „Potrzebujemy dedykowanego serwera bezpieczeństwa, regularnych skanów compliance, centralnego zbierania logów i hardeningu systemów." Ten projekt to właśnie to — budujemy Security Operations Center (SOC) na dedykowanym serwerze i zabezpieczamy całą infrastrukturę zgodnie z CIS Benchmark i NIST SP 800-53.

---

## 2. Kluczowe koncepty

### Defense in Depth (obrona w głąb)
**Analogia:** To jak zabezpieczenie domu — masz ogrodzenie (firewall), zamek w drzwiach (SSH hardening), alarm (auditd), kamery (SIEM/logi), czujniki ruchu (AIDE), i ochroniarza który reaguje na alarmy (fail2ban). Jeśli złodziej przejdzie przez jedno zabezpieczenie, następne go zatrzyma.

W projekcie warstwy to:
- **Warstwa sieci** — firewalld z rich rules per serwer
- **Warstwa systemu** — kernel hardening (sysctl), SELinux enforcing
- **Warstwa dostępu** — SSH hardening, PAM (z projektu 04)
- **Warstwa audytu** — auditd (kto co robił), AIDE (kto zmienił pliki)
- **Warstwa detekcji** — fail2ban (blokowanie brute-force)
- **Warstwa logów** — Loki SIEM (centralne zbieranie logów)
- **Warstwa compliance** — OpenSCAP, Lynis (czy spełniamy standardy)

### SIEM (Security Information and Event Management)
**Analogia:** SIEM to jak centrum monitoringu w banku — wszystkie kamery (logi) z różnych pomieszczeń (serwerów) wyświetlają się na jednym ekranie. Ochroniarz widzi co się dzieje wszędzie naraz.

W naszym projekcie:
- **Loki** (na node5) — zbiera i przechowuje logi
- **Promtail** (na node1-4) — agent który czyta logi i wysyła do Loki
- **Grafana** (na node5) — dashboardy do przeglądania logów

Promtail czyta `/var/log/secure`, `/var/log/messages`, `/var/log/audit/audit.log` i inne — pakuje je i wysyła do Loki przez HTTP (port 3100).

### Compliance Scanning
**Analogia:** To jak przegląd techniczny samochodu. Mechanik (skaner) sprawdza czy auto (serwer) spełnia normy (CIS Benchmark). Dostajesz raport — co jest OK, co trzeba naprawić.

Dwa narzędzia:
- **OpenSCAP** — automatyczny skaner zgodności z profilami CIS, NIST, STIG. Generuje raport HTML z wynikiem pass/fail dla każdej kontroli
- **Lynis** — audytor bezpieczeństwa. Daje „Hardening Index" (0-100) i listę sugestii

### Kernel Hardening (sysctl)
**Analogia:** Domyślne ustawienia systemu to jak domyślne ustawienia fabryczne routera — działają, ale nie są bezpieczne. Hardening to zmiana tych ustawień na bezpieczne.

Kluczowe parametry:
- `net.ipv4.ip_forward = 0` — serwer nie jest routerem, nie przekazuje pakietów
- `net.ipv4.conf.all.accept_redirects = 0` — ignoruj ICMP redirects (atak MITM)
- `net.ipv4.tcp_syncookies = 1` — ochrona przed SYN flood
- `kernel.randomize_va_space = 2` — ASLR (Address Space Layout Randomization) — utrudnia exploity
- `kernel.dmesg_restrict = 1` — zwykły user nie widzi logów kernela
- `fs.suid_dumpable = 0` — brak core dump dla SUID programów

### firewalld z rich rules
**Analogia:** Firewall to strażnik przy bramie. Zwykłe reguły mówią „wpuść każdego z biletem na koncert" (allow port 80). Rich rules mówią „wpuść TYLKO osoby z biletem VIP, z tej konkretnej firmy, max 10 na minutę" (source IP + port + rate limiting).

Przykład z projektu — node2 (baza danych):
```
# MariaDB tylko z web servera (node1)
rule family="ipv4" source address="10.28.0.201" port port="3306" protocol="tcp" accept
# Blokuj i loguj inne próby
rule family="ipv4" port port="3306" protocol="tcp" log prefix="[DB-BLOCKED] " drop
```

### auditd (System Auditing)
**Analogia:** auditd to czarna skrzynka samolotu. Rejestruje KTO, CO, KIEDY i GDZIE zrobił w systemie. Jeśli ktoś zmienił `/etc/passwd` o 3 w nocy — auditd to zapisał.

Konfiguracja w `/etc/audit/rules.d/`:
- Monitorowanie zmian w plikach konfiguracyjnych
- Monitorowanie komend sudo
- Monitorowanie logowań i wylogowań
- Monitorowanie zmian uprawnień plików

### AIDE (File Integrity Monitoring)
**Analogia:** AIDE robi „zdjęcie" wszystkich ważnych plików (hash SHA256). Następnego dnia robi kolejne zdjęcie i porównuje. Jeśli cokolwiek się zmieniło — alarm.

Workflow:
1. `aide --init` — tworzy bazę danych z hashami plików
2. Codziennie o 5:00 (cron) — `aide --check` porównuje stan obecny z bazą
3. Jeśli plik zmieniony — raport do `/var/log/aide/aide-report.txt`

### fail2ban
**Analogia:** Wyobraź sobie bramkarza w klubie. Jeśli ktoś 5 razy próbuje wejść z fałszywym dowodem (5 nieudanych logowań SSH), bramkarz blokuje mu wejście na godzinę (ban IP na 3600s).

Konfiguracja:
- Monitoruje `/var/log/secure` (logi SSH)
- Po 5 nieudanych próbach w 10 minut → ban IP na 1 godzinę
- Ignoruje lokalną sieć lab (10.28.0.0/24)

### Dedykowany Security Server (separacja obowiązków)
**Analogia:** W firmie dział bezpieczeństwa ma własne biuro, własne systemy, własny dostęp. Nie dzielą komputerów z programistami. Jeśli ktoś zhakuje serwer produkcyjny, logi bezpieczeństwa są bezpieczne na osobnym serwerze.

node3 (monitoring) ≠ node5 (security):
- node3 = Prometheus/Grafana = zespół DevOps/SRE = metryki wydajności
- node5 = Loki/Wazuh/OpenSCAP = zespół Security = logi bezpieczeństwa, compliance

---

## 3. Co się dzieje krok po kroku

### Faza 0: Security Server (node5)
1. Ansible instaluje pakiety bazowe na node5
2. Tworzy katalogi (`/opt/security`, `/var/log/security`, `/var/log/compliance`)
3. Konfiguruje firewall — otwiera porty dla Loki (3100), Wazuh (1514/1515), Grafana (3000)
4. Ustawia SELinux na enforcing

### Faza 0b: Loki SIEM
1. Tworzy użytkownika systemowego `loki`
2. Pobiera binary Loki z GitHub (v2.9.3)
3. Generuje konfigurację z szablonu (`loki-config.yml.j2`)
4. Tworzy systemd service i uruchamia
5. Czeka aż Loki odpowie na `/ready` (health check)

### Faza 1: Promtail na node1-4
1. Tworzy użytkownika `promtail` z dostępem do grup `adm` i `systemd-journal`
2. Pobiera binary Promtail
3. Generuje konfigurację — wskazuje na Loki (`http://10.28.0.205:3100`)
4. Definiuje jakie logi czytać (`/var/log/secure`, `/var/log/messages`, itp.)
5. Tworzy systemd service i uruchamia

### Faza 2: Compliance Tools
1. Instaluje OpenSCAP + SCAP Security Guide na wszystkich nodach
2. Weryfikuje dostępność profili (CIS, NIST, STIG)
3. Instaluje Lynis z EPEL
4. Opcjonalnie: uruchamia baseline scan (przed hardening)

### Faza 3: Hardening
1. **Kernel** — wgrywa `/etc/sysctl.d/99-security.conf`, blacklistuje niebezpieczne moduły
2. **Firewall** — per-serwer reguły (node1: HTTP/HTTPS, node2: MariaDB tylko z node1, itp.)
3. **SSH** — wgrywa hardened `sshd_config`, ustawia banner

### Faza 4: Detection
1. **auditd** — instaluje reguły audytu CIS Benchmark
2. **AIDE** — inicjalizuje bazę danych, ustawia cron na codzienne sprawdzanie
3. **fail2ban** — konfiguruje jail dla SSH, uruchamia

---

## 4. Oczekiwany wynik

- `curl http://10.28.0.205:3100/ready` → `ready`
- `systemctl status promtail` na node1-4 → active (running)
- `oscap xccdf eval --profile cis ...` → raport HTML z wynikiem compliance
- `lynis audit system` → Hardening Index > 75
- `sysctl net.ipv4.ip_forward` → `0`
- `firewall-cmd --list-all` na node2 → MariaDB tylko z 10.28.0.201
- `auditctl -s` → enabled=1
- `aide --check` → no differences (na świeżym systemie)
- `fail2ban-client status sshd` → jail active

---

## 5. Dlaczego to ważne w produkcji

- **Compliance** — audytorzy (ISO 27001, PCI-DSS, SOC2) wymagają dowodów na hardening, centralne logowanie, file integrity monitoring
- **Incident Response** — centralne logi w SIEM pozwalają szybko znaleźć co się stało, kiedy i kto to zrobił
- **Forensics** — auditd + AIDE = dowody cyfrowe na potrzeby śledztwa
- **Regulatory** — NIST SP 800-53, CIS Benchmark to standardy wymagane w sektorze finansowym, zdrowotnym, rządowym
- **Automatyzacja** — ręczny hardening 100 serwerów to tygodnie pracy. Ansible robi to w minuty, powtarzalnie

---

## 6. Co musisz umieć wytłumaczyć

1. Czym jest Defense in Depth i jakie warstwy wdrożyłeś?
2. Dlaczego Security Server jest oddzielony od monitoringu? (separacja obowiązków)
3. Jak działa Loki + Promtail? (agent → push → SIEM → query)
4. Czym różni się OpenSCAP od Lynis? (automatyczne compliance vs security audit)
5. Jakie parametry sysctl zmieniłeś i dlaczego? (ip_forward, ASLR, syncookies)
6. Jak działają rich rules w firewalld? (source IP + port + rate limiting)
7. Co monitoruje auditd i jak to się różni od zwykłych logów?
8. Jak działa AIDE i czym różni się od antywirusa? (integrity vs malware)
9. Jak fail2ban chroni przed brute-force? (analiza logów → ban IP)
10. Co to jest CIS Benchmark i jak mierzysz compliance? (profil → skan → raport → remediacja)

---

## 7. Najczęstsze błędy

1. **Hardening przed baseline scan** — zawsze zrób skan PRZED i PO hardening, żeby pokazać postęp
2. **Firewall blokujący komunikację między serwerami** — testuj po jednym nodzie (`-l node1`), nie na wszystkich naraz
3. **Kernel hardening psujący usługi** — `ip_forward=0` złamie routing jeśli serwer jest routerem/load balancerem
4. **AIDE false positives** — po aktualizacji pakietów trzeba odświeżyć bazę AIDE (`aide --update`), inaczej każda zmiana to alarm
5. **fail2ban banujący control node** — dodaj IP Ansible control node do `ignoreip`
6. **Zapomnienie o SELinux** — nowe usługi (Loki, Promtail) mogą wymagać SELinux booleans lub custom policies
7. **Loki bez retencji** — bez `retention_period` logi rosną w nieskończoność i zapełniają dysk
8. **Promtail bez dostępu do logów** — user `promtail` musi być w grupach `adm` i `systemd-journal`
