# Plan implementacji: Projekt 03 — Backup & Disaster Recovery

**Data:** 2026-03-09
**Status:** Zrealizowany

---

## Co chcę osiągnąć

Zbudować kompletny system backupu i disaster recovery z dedykowanym backup serverem (node4), automatycznym backupem plików (rsync), baz danych (mysqldump), rotacją GFS (Grandfather-Father-Son) i procedurami odtwarzania.

## Po co to robię

- Nauka strategii backup (3-2-1 rule, GFS rotation)
- Nauka rsync, mysqldump, cron, shell scripting
- Demonstracja DR planning (RTO/RPO)
- Portfolio — backup to krytyczny element każdej infrastruktury

## Stan obecny

Infrastruktura z projektów 00-02 jest gotowa. Dane do backupu:
- node1: 3 strony WWW (/var/www/company, blog, shop), konfiguracja Apache
- node2: 2 bazy danych (blog_db, shop_db), konfiguracja MariaDB
- node3: Prometheus, Grafana — konfiguracja i dane

## Kroki implementacji

1. **Włączenie node4** — dedykowany backup server

2. **Rola `backup-server`** (node4):
   - Użytkownik `backup` (UID 5000) z kluczem SSH ED25519
   - Struktura katalogów: /backup/{daily,weekly,monthly,databases,configs}
   - Skrypty bash: backup-files.sh, backup-cleanup.sh, backup-verify.sh, backup-report.sh
   - Skrypty restore: restore-files.sh, restore-database.sh
   - Harmonogram cron (6 zadań)

3. **Rola `backup-client`** (node1, node2, node3):
   - Dystrybucja klucza publicznego backup servera
   - Użytkownik `backup` z authorized_keys
   - Hooki pre/post-backup
   - Lista pakietów RPM (do odtwarzania)

4. **Rola `database-backup`** (node2):
   - Użytkownik MariaDB `backup_user` (SELECT, LOCK TABLES, SHOW VIEW)
   - Skrypt local-db-backup.sh (mysqldump + gzip)
   - Cron job na node2

5. **Retencja GFS:**
   - Daily: 7 dni (incremental rsync z --link-dest)
   - Weekly: 4 tygodnie (full backup, niedziela 03:00)
   - Monthly: 12 miesięcy (full backup, 1. dzień miesiąca)

6. **Playbooki operacyjne:**
   - `run-backup.yml` — ręczne uruchomienie backupu
   - `verify-backup.yml` — weryfikacja integralności
   - `restore.yml` — procedura odtwarzania

## Ryzyka

- Klucz SSH musi być wygenerowany na backup serverze PRZED konfiguracją klientów
- rsync jako root na klientach — wymaga sudo NOPASSWD dla użytkownika backup
- Brak miejsca na dysku — retencja musi być odpowiednio skonfigurowana
- mysqldump blokuje tabele — użyć --single-transaction dla InnoDB

## Kryteria zakończenia

- Automatyczne backupy działają (cron)
- Backup plików 3 stron WWW + 2 baz danych
- Weryfikacja backupu nie zgłasza błędów
- Skrypty restore działają
- Połączenie SSH backup→klienci bez hasła
- Playbook idempotentny
