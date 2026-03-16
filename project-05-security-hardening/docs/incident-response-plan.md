# Incident Response Plan

## 1. Cel

Plan reagowania na incydenty bezpieczeństwa w infrastrukturze lab.

## 2. Klasyfikacja incydentów

| Poziom | Opis | Przykłady | SLA |
|--------|------|-----------|-----|
| **P1 - Krytyczny** | Kompromitacja systemu, wyciek danych | Ransomware, root access | 15 min |
| **P2 - Wysoki** | Aktywny atak, próba włamania | Brute-force, exploit | 1 godz |
| **P3 - Średni** | Podejrzana aktywność | Failed logins, port scan | 4 godz |
| **P4 - Niski** | Anomalia, policy violation | Weak password, config drift | 24 godz |

## 3. Fazy reagowania

### 3.1 Identyfikacja

**Źródła alertów:**
- Loki SIEM (node5) - analiza logów
- fail2ban - blokady IP
- AIDE - zmiany w plikach
- Wazuh - alerty HIDS

**Weryfikacja:**
```bash
# Sprawdź logi bezpieczeństwa
ssh node5 "curl -G 'http://localhost:3100/loki/api/v1/query' --data-urlencode 'query={job=\"security\"} |= \"Failed\"'"

# Sprawdź fail2ban
ssh nodeX "sudo fail2ban-client status sshd"

# Sprawdź AIDE
ssh nodeX "sudo aide --check"
```

### 3.2 Containment (Izolacja)

**Natychmiastowe działania:**

```bash
# Zablokuj podejrzane IP
ssh nodeX "sudo firewall-cmd --add-rich-rule='rule family=ipv4 source address=ATTACKER_IP drop'"

# Wyłącz kompromitowane konto
ssh nodeX "sudo usermod -L compromised_user"

# Izoluj serwer (ostateczność)
ssh nodeX "sudo firewall-cmd --set-default-zone=drop"
```

### 3.3 Eradykacja

**Usunięcie zagrożenia:**

1. Identyfikacja wektora ataku
2. Usunięcie malware/backdoorów
3. Zmiana kompromitowanych credentials
4. Patch podatności

```bash
# Sprawdź procesy
ssh nodeX "sudo ps auxf"

# Sprawdź połączenia sieciowe
ssh nodeX "sudo ss -tulpn"

# Sprawdź crontab
ssh nodeX "sudo crontab -l; sudo ls -la /etc/cron.*"
```

### 3.4 Recovery (Odtworzenie)

**Przywrócenie normalnej pracy:**

```bash
# Przywróć z backupu (project-03)
cd ../project-03-backup-dr/ansible
ansible-playbook playbooks/restore-files.yml -e "target_host=nodeX"

# Ponownie zastosuj hardening
cd ../project-05-security-hardening/ansible
ansible-playbook playbooks/site.yml -l nodeX
```

### 3.5 Lessons Learned

**Post-incident review:**
- Co się stało?
- Jak wykryto?
- Jak można było zapobiec?
- Jakie zmiany wprowadzić?

## 4. Kontakty

| Rola | Kontakt | Odpowiedzialność |
|------|---------|------------------|
| Security Lead | security@lab.local | Koordynacja IR |
| Sysadmin | admin@lab.local | Techniczne działania |
| Management | manager@lab.local | Decyzje eskalacyjne |

## 5. Narzędzia IR

### Forensics
```bash
# Zrzut pamięci
ssh nodeX "sudo dd if=/dev/mem of=/tmp/memdump.raw"

# Timeline plików
ssh nodeX "sudo find / -mtime -1 -type f 2>/dev/null"

# Logi audit
ssh nodeX "sudo ausearch -ts today"
```

### Log Analysis
```bash
# Query Loki
curl -G "http://10.28.0.205:3100/loki/api/v1/query_range" \
  --data-urlencode 'query={host="nodeX"} |= "error"' \
  --data-urlencode 'start=1hour'
```

## 6. Checklist

### P1/P2 Incident
- [ ] Powiadom Security Lead
- [ ] Izoluj zagrożony system
- [ ] Zachowaj dowody (logi, memory dump)
- [ ] Identyfikuj zakres kompromitacji
- [ ] Usuń zagrożenie
- [ ] Przywróć z backupu
- [ ] Zastosuj hardening
- [ ] Dokumentuj incydent
- [ ] Przeprowadź review

### P3/P4 Incident
- [ ] Zweryfikuj alert
- [ ] Oceń ryzyko
- [ ] Podejmij działania naprawcze
- [ ] Dokumentuj
