# Learning Guide: Projekt 03 — Backup & Disaster Recovery

## 1. Co robimy i dlaczego

Masz działające strony WWW, bazy danych i monitoring. Co się stanie, gdy dysk na node2 padnie? Gdy ktoś przypadkowo usunie bazę danych? Gdy ransomware zaszyfruje pliki? Bez backupu — katastrofa. Z backupem — odtworzenie w ciągu godzin. Ten projekt buduje kompletny system backupu z dedykowanym serwerem, automatyczną rotacją i procedurami odtwarzania.

---

## 2. Kluczowe koncepty

### Zasada 3-2-1
**Analogia:** Wyobraź sobie, że masz ważne zdjęcia rodzinne. Zasada 3-2-1 mówi: trzymaj 3 kopie (oryginał + 2 kopie), na 2 różnych nośnikach (dysk + chmura), z 1 kopią poza lokalizacją (offsite). Jeśli pożar zniszczy dom — masz kopię w chmurze. Jeśli chmura padnie — masz kopię na dysku.

W projekcie:
- **Kopia 1** — dane produkcyjne (node1, node2, node3)
- **Kopia 2** — backup na dedykowanym serwerze (node4)
- **Kopia 3** — (opcjonalnie) offsite (S3, NFS)

### RTO i RPO — miary odporności
**Analogia:**
- **RPO (Recovery Point Objective)** — ile danych MAKSYMALNIE możesz stracić. RPO = 24h oznacza: akceptujesz utratę danych z ostatnich 24 godzin (backup dzienny)
- **RTO (Recovery Time Objective)** — ile czasu MAKSYMALNIE trwa odtworzenie. RTO = 4h oznacza: od momentu awarii do pełnej pracy — max 4 godziny

W projekcie: RPO = 24h (daily backup o 02:00), RTO = 4h (procedura restore jest udokumentowana i przetestowana).

### Rotacja GFS (Grandfather-Father-Son)
**Analogia:** Wyobraź sobie album ze zdjęciami. Codziennie robisz zdjęcie (daily/son). W niedzielę jedno z nich jest „zdjęciem tygodnia" (weekly/father). Pierwszego dnia miesiąca — „zdjęciem miesiąca" (monthly/grandfather). Codzienne zdjęcia kasujemy po 7 dniach, tygodniowe po 4 tygodniach, miesięczne po 12 miesiącach.

| Typ | Kiedy | Retencja | Metoda |
|-----|-------|----------|--------|
| Daily (Son) | Codziennie 02:00 | 7 dni | rsync incremental |
| Weekly (Father) | Niedziela 03:00 | 4 tygodnie | rsync full |
| Monthly (Grandfather) | 1. miesiąca 04:00 | 12 miesięcy | rsync full + archiwum |

### rsync — synchronizacja plików
**Analogia:** rsync to jak inteligentny kurier. Zamiast kopiować WSZYSTKIE paczki (full copy), sprawdza co się zmieniło od ostatniej dostawy i przynosi tylko nowe lub zmienione paczki. Oszczędza czas i transfer.

Kluczowe flagi:
```bash
rsync -avz --delete \
  --link-dest=/backup/daily/node1/latest \    # ← hardlinki do poprzedniego backupu
  backup@node1:/var/www/ \                     # ← źródło (pull z klienta)
  /backup/daily/node1/2026-03-09/              # ← cel (backup server)
```

- `-a` — archiwizuj (uprawnienia, właściciel, czas)
- `-v` — verbose
- `-z` — kompresja podczas transferu
- `--delete` — usuń pliki, których nie ma w źródle
- `--link-dest` — hardlinki do poprzedniej kopii (oszczędność dysku!)

### Hardlinki — magia oszczędności dysku
**Analogia:** Hardlink to jak skrót na pulpicie — dwa „pliki" wskazują na te same dane na dysku. Jeśli plik się nie zmienił od wczoraj, rsync tworzy hardlink zamiast kopii. Wynik: 7 daily backupów zajmuje miejsce jak 1 full + zmiany.

```
/backup/daily/
├── 2026-03-03/var/www/index.html  ─┐
├── 2026-03-04/var/www/index.html  ─┤── ten sam blok na dysku (hardlink)
├── 2026-03-05/var/www/index.html  ─┘
├── 2026-03-06/var/www/index.html  ──── NOWY blok (plik się zmienił)
```

### mysqldump — backup bazy danych
**Analogia:** mysqldump to jak zrobienie „zdjęcia" bazy danych w postaci tekstu (SQL). Zamiast kopiować pliki binarne (/var/lib/mysql), generujesz skrypt SQL, który odtworzy strukturę tabel i dane.

```bash
mysqldump --single-transaction \    # ← spójny snapshot (nie blokuje tabel InnoDB)
  --routines --triggers \           # ← procedury i triggery
  -u backup_user -p \
  blog_db | gzip > blog_db_2026-03-09.sql.gz
```

Dlaczego `--single-transaction`? Bo normalne `mysqldump` blokuje tabele (LOCK TABLES). Z `--single-transaction` robi snapshot bez blokowania — aplikacja działa normalnie.

### Dedykowany użytkownik backup
**Analogia:** Użytkownik `backup` to jak pracownik firmy kurierskiej. Ma klucz (SSH key) do magazynów (node1-3), ale może TYLKO zabierać paczki (rsync read-only). Nie może zmieniać towaru ani konfigurować alarmów.

Separacja od użytkownika `ansible`:
- `ansible` — zarządzanie konfiguracją (pełne sudo). Używany przez control node
- `backup` — operacje backupu (rsync). Używany przez backup server (node4)

Klucz SSH ED25519 generowany na node4, dystrybuowany na node1-3 do `authorized_keys`.

### Dwuetapowy backup bazy danych
**Analogia:** Backup bazy to jak dwuetapowy transport towaru. Najpierw magazynier (node2) pakuje towar do paczki (mysqldump → /backup/databases/). Potem kurier (node4) zabiera paczkę (rsync → /backup/daily/node2/).

1. **Etap 1** (node2, cron o 01:30): `local-db-backup.sh` → mysqldump + gzip → `/backup/databases/`
2. **Etap 2** (node4, cron o 02:00): `backup-files.sh` → rsync → `/backup/daily/node2/` (zawiera też dumpy)

---

## 3. Co się dzieje krok po kroku

### Wdrożenie:

1. **`setup-backup-server.yml`** (node4):
   - Tworzy użytkownika `backup` (UID 5000)
   - Generuje klucz SSH ED25519
   - Tworzy strukturę /backup/{daily,weekly,monthly,databases,configs}
   - Instaluje 6 skryptów bash do /opt/backup/scripts/
   - Konfiguruje 6 cron jobów

2. **`setup-backup-clients.yml`** (node1, node2, node3):
   - Pobiera klucz publiczny z node4
   - Tworzy użytkownika `backup` z authorized_keys
   - Na node2 dodatkowo: użytkownik MariaDB `backup_user`, skrypt local-db-backup.sh

### Codzienny backup (automatyczny):

1. **01:30** — node2: `local-db-backup.sh` robi mysqldump blog_db i shop_db
2. **02:00** — node4: `backup-files.sh` rsync'uje pliki z node1, node2, node3
3. **05:00** — node4: `backup-cleanup.sh` usuwa backupy starsze niż retencja
4. **06:00** — node4: `backup-verify.sh` sprawdza integralność
5. **07:00** — node4: `backup-report.sh` generuje raport dzienny

---

## 4. Oczekiwany wynik

- `sudo -u backup ssh backup@10.28.0.201 "hostname"` z node4 → `node1.lab.local` (bez hasła)
- `ls /backup/daily/` na node4 → katalogi node1/, node2/, node3/
- `ls /backup/daily/node1/latest/var/www/` → company/, blog/, shop/
- `ls /backup/daily/node2/latest/backup/databases/` → blog_db/, shop_db/ z plikami .sql.gz
- `sudo crontab -l -u backup` na node4 → 6 zaplanowanych zadań
- `sudo -u backup /opt/backup/scripts/backup-verify.sh` → PASSED

---

## 5. Dlaczego to ważne w produkcji

- **Compliance** — każdy standard (ISO 27001, PCI-DSS, SOC2) wymaga udokumentowanej polityki backupu
- **Ransomware** — offline backup na osobnym serwerze to ostatnia linia obrony
- **Ludzki błąd** — `DROP TABLE` lub `rm -rf` — backup ratuje
- **Audytowalność** — logi backupu, raporty weryfikacji, udokumentowane procedury restore
- **SLA** — RPO/RTO to zobowiązania wobec klienta. Bez backupu — nie dotrzymasz SLA
- **DR Testing** — regularnie testuj restore! Backup bez testu odtwarzania jest bezwartościowy

---

## 6. Co musisz umieć wytłumaczyć

1. Co to jest zasada 3-2-1 i jak ją realizujesz?
2. Czym różni się RPO od RTO? Jakie są w twoim projekcie?
3. Jak działa rotacja GFS? Ile backupów trzymasz jednocześnie?
4. Jak rsync oszczędza czas i dysk? (incremental, hardlinki, --link-dest)
5. Dlaczego `--single-transaction` w mysqldump? (brak blokowania tabel)
6. Dlaczego osobny użytkownik `backup` zamiast `ansible`? (separacja obowiązków)
7. Jak weryfikujesz poprawność backupu? (backup-verify.sh, integralność, aktualność)
8. Jak wygląda procedura restore? (skrypty, kolejność, weryfikacja)
9. Co to jest hardlink i jak pomaga w backupie? (oszczędność dysku)
10. Czym różni się backup plików od backup bazy danych? (rsync vs mysqldump)

---

## 7. Najczęstsze błędy

1. **Backup server PRZED klientami** — klucz SSH musi być wygenerowany na node4 ZANIM konfigurujemy klientów
2. **mysqldump bez --single-transaction** — blokuje tabele, aplikacja się „zamraża"
3. **Brak testu restore** — „backup działa" to za mało. Regularnie odtwarzaj i sprawdzaj dane
4. **rsync bez --delete** — usunięte pliki nadal istnieją w backupie (niespójność)
5. **Cron timing** — local-db-backup.sh MUSI odpalić PRZED backup-files.sh (01:30 vs 02:00)
6. **Brak monitoringu backupów** — backup cicho failuje, nikt nie zauważa przez tygodnie
7. **Pełny dysk na backup serverze** — cleanup musi działać! Monitoruj df -h /backup
8. **Uprawnienia użytkownika backup w MariaDB** — za dużo (ALL PRIVILEGES) lub za mało (brak LOCK TABLES)
