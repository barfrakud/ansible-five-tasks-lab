# Disaster Recovery Runbook

## 1. Przegląd

Ten runbook zawiera procedury odtwarzania po awarii dla infrastruktury laboratoryjnej.

## 2. Scenariusze DR

| Scenariusz | RTO | RPO | Priorytet |
|------------|-----|-----|-----------|
| Awaria pojedynczego serwera | 2h | 24h | Wysoki |
| Uszkodzenie bazy danych | 1h | 24h | Krytyczny |
| Awaria całej infrastruktury | 4h | 24h | Krytyczny |
| Przypadkowe usunięcie plików | 30min | 24h | Średni |

## 3. Kontakty alarmowe

| Rola | Kontakt | Eskalacja |
|------|---------|-----------|
| Administrator | admin@lab.local | - |
| Backup | backup@lab.local | Administrator |

## 4. DR-001: Awaria Web Servera (node1)

### Symptomy
- Brak odpowiedzi HTTP
- SSH niedostępne
- VM nie uruchamia się

### Procedura

#### Krok 1: Diagnoza (5 min)
```bash
# Z control node
ping 10.28.0.201
ssh ansible@10.28.0.201

# Sprawdź status VM w VirtualBox
VBoxManage list runningvms
```

#### Krok 2: Próba naprawy (15 min)
```bash
# Restart VM
vagrant reload node1

# Jeśli nie działa - odtwórz VM
vagrant destroy node1
vagrant up node1
```

#### Krok 3: Odtworzenie konfiguracji (30 min)
```bash
# Na control node
cd project-01-lamp-stack/ansible
ansible-playbook playbooks/site.yml --limit node1
```

#### Krok 4: Odtworzenie danych (30 min)
```bash
# Na backup serverze
ssh ansible@10.28.0.204
sudo -u backup /opt/backup/scripts/restore-files.sh node1 /var/www
```

#### Krok 5: Weryfikacja (15 min)
```bash
curl http://10.28.0.201/
curl http://10.28.0.201/info.php
curl http://10.28.0.201/db-test.php
```

### Czas całkowity: ~1.5h

---

## 5. DR-002: Uszkodzenie bazy danych (node2)

### Symptomy
- Błędy aplikacji "Database connection failed"
- MariaDB nie uruchamia się
- Uszkodzone tabele

### Procedura

#### Krok 1: Diagnoza (5 min)
```bash
ssh ansible@10.28.0.204
sudo systemctl status mariadb
sudo journalctl -u mariadb -n 50
```

#### Krok 2: Próba naprawy (15 min)
```bash
# Sprawdź i napraw tabele
sudo mysqlcheck --all-databases --auto-repair

# Jeśli nie działa - restart
sudo systemctl restart mariadb
```

#### Krok 3: Odtworzenie z backupu (30 min)
```bash
# Na backup serverze
sudo -u backup /opt/backup/scripts/restore-database.sh webapp_db
```

#### Krok 4: Weryfikacja (10 min)
```bash
mysql -e "SELECT COUNT(*) FROM webapp_db.users;"
curl http://10.28.0.201/db-test.php
```

### Czas całkowity: ~1h

---

## 6. DR-003: Pełne odtworzenie infrastruktury

### Symptomy
- Wszystkie VM niedostępne
- Host fizyczny wymaga reinstalacji
- Katastrofa (pożar, powódź)

### Procedura

#### Krok 1: Przygotowanie środowiska (30 min)
```bash
# Zainstaluj VirtualBox i Vagrant
# Sklonuj repozytorium
git clone <repo-url>
cd five-projects-rhel-sysadmin-ansible
```

#### Krok 2: Uruchom infrastrukturę bazową (45 min)
```bash
cd project-00-infrastructure/vagrant
vagrant up
```

#### Krok 3: Wdróż LAMP Stack (30 min)
```bash
cd ../../project-01-lamp-stack/ansible
ansible-playbook playbooks/site.yml
```

#### Krok 4: Odtwórz dane z offsite backupu (60 min)
```bash
# Pobierz backupy z offsite storage
# Skopiuj na backup server
# Uruchom restore
```

#### Krok 5: Weryfikacja (30 min)
```bash
# Sprawdź wszystkie usługi
ansible all -m shell -a "systemctl status httpd mariadb"

# Sprawdź aplikację
curl http://10.28.0.201/
```

### Czas całkowity: ~3-4h

---

## 7. Checklist post-DR

- [ ] Wszystkie usługi działają
- [ ] Dane są kompletne
- [ ] Backupy są wznowione
- [ ] Monitoring działa
- [ ] Dokumentacja incydentu wypełniona
- [ ] Lessons learned zapisane
- [ ] Procedury zaktualizowane (jeśli potrzeba)

## 8. Testowanie DR

### Harmonogram testów

| Test | Częstotliwość | Ostatni test |
|------|---------------|--------------|
| Restore pojedynczego pliku | Miesięcznie | - |
| Restore bazy danych | Kwartalnie | - |
| Pełny DR test | Rocznie | - |

### Procedura testu

1. Zaplanuj okno testowe
2. Powiadom zainteresowanych
3. Wykonaj test według runbooka
4. Zmierz RTO/RPO
5. Udokumentuj wyniki
6. Zaktualizuj procedury

## 9. Metryki DR

| Metryka | Cel | Aktualny |
|---------|-----|----------|
| RTO | < 4h | - |
| RPO | < 24h | - |
| Sukces testów | 100% | - |
| Czas od ostatniego testu | < 90 dni | - |
