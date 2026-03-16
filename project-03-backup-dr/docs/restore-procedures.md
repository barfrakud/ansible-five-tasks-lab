# Procedury Odtwarzania (Restore)

## 1. Przegląd

Ten dokument zawiera szczegółowe procedury odtwarzania danych z backupu.

## 2. Przed rozpoczęciem

### Checklist
- [ ] Zidentyfikuj zakres problemu (pojedynczy plik, katalog, cały serwer)
- [ ] Określ punkt w czasie do odtworzenia
- [ ] Sprawdź dostępność backupów
- [ ] Powiadom zainteresowane strony
- [ ] Przygotuj plan rollback

### Dostęp do backupów

```bash
# Zaloguj się na backup server
ssh ansible@10.28.0.204

# Przełącz na użytkownika backup
sudo -u backup -i

# Sprawdź dostępne backupy
ls -la /backup/daily/
ls -la /backup/databases/
```

## 3. Procedura: Odtworzenie pojedynczego pliku

### Krok 1: Znajdź plik w backupie

```bash
# Szukaj pliku
find /backup/daily/node1/latest -name "nazwa_pliku"

# Lub przejrzyj strukturę
ls -la /backup/daily/node1/latest/etc/
```

### Krok 2: Skopiuj plik na serwer docelowy

```bash
# Z backup servera (przez ansible user)
scp /backup/daily/node1/latest/etc/httpd/conf/httpd.conf \
    ansible@10.28.0.201:/tmp/httpd.conf.restored

# Na serwerze docelowym - zamień plik
ssh ansible@10.28.0.201
sudo cp /tmp/httpd.conf.restored /etc/httpd/conf/httpd.conf.restored
mv /etc/httpd/conf/httpd.conf /etc/httpd/conf/httpd.conf.backup
mv /etc/httpd/conf/httpd.conf.restored /etc/httpd/conf/httpd.conf
systemctl restart httpd
```

## 4. Procedura: Odtworzenie katalogu

### Użycie skryptu restore-files.sh

```bash
# Na backup serverze jako użytkownik backup
/opt/backup/scripts/restore-files.sh node1 /var/www

# Lub konkretna data
/opt/backup/scripts/restore-files.sh node1 /var/www 20241201_020000
```

### Ręczne odtworzenie

```bash
# Backup przed restore
ssh ansible@10.28.0.201 "sudo tar czf /tmp/pre-restore-www.tar.gz /var/www"

# Rsync z backupu (do tymczasowego katalogu)
rsync -avz /backup/daily/node1/latest/var/www/ ansible@10.28.0.201:/tmp/www-restore/

# Na serwerze docelowym - skopiuj z uprawnieniami root
ssh ansible@10.28.0.201 "sudo rsync -av --delete /tmp/www-restore/ /var/www/"

# Przywróć uprawnienia SELinux
ssh ansible@10.28.0.201 "sudo restorecon -Rv /var/www"
```

## 5. Procedura: Odtworzenie bazy danych

### Użycie skryptu restore-database.sh

```bash
# Na backup serverze jako użytkownik backup
/opt/backup/scripts/restore-database.sh webapp_db

# Konkretny plik backupu
/opt/backup/scripts/restore-database.sh webapp_db webapp_db_20241201_023000.sql.gz
```

### Ręczne odtworzenie

```bash
# Znajdź najnowszy backup
ls -lt /backup/databases/webapp_db/

# Utwórz backup przed restore
mysqldump webapp_db | gzip > /tmp/pre-restore-webapp_db.sql.gz

# Odtwórz bazę
gunzip -c /backup/databases/webapp_db/webapp_db_latest.sql.gz | mysql webapp_db

# Weryfikacja
mysql webapp_db -e "SHOW TABLES;"
```

## 6. Procedura: Pełne odtworzenie serwera (Bare Metal)

### Krok 1: Przygotowanie nowej maszyny

```bash
# Zainstaluj AlmaLinux 9 minimal
# Skonfiguruj sieć (IP, gateway, DNS)
# Ustaw hostname
```

### Krok 2: Instalacja podstawowych pakietów

```bash
dnf install -y rsync openssh-clients
```

### Krok 3: Odtworzenie z backupu

```bash
# Odtwórz /etc (konfiguracja)
rsync -avz backup@10.28.0.204:/backup/daily/node1/latest/etc/ /etc/

# Odtwórz aplikacje
rsync -avz backup@10.28.0.204:/backup/daily/node1/latest/var/www/ /var/www/
rsync -avz backup@10.28.0.204:/backup/daily/node1/latest/opt/app/ /opt/app/
```

### Krok 4: Reinstalacja pakietów

```bash
# Użyj listy pakietów z backupu
cat /etc/packages.list | xargs dnf install -y
```

### Krok 5: Przywróć SELinux contexts

```bash
restorecon -Rv /etc
restorecon -Rv /var/www
restorecon -Rv /opt/app
```

### Krok 6: Uruchom usługi

```bash
systemctl restart httpd
systemctl restart php-fpm
systemctl status httpd php-fpm
```

## 7. Procedura: Odtworzenie z Ansible

### Użycie playbooka restore.yml

```bash
# Dry-run (sprawdź co zostanie zmienione)
ansible-playbook playbooks/restore.yml \
    -e "target_host=node1" \
    -e "type=files" \
    -e "path=/var/www" \
    --check

# Wykonaj restore
ansible-playbook playbooks/restore.yml \
    -e "target_host=node1" \
    -e "type=files" \
    -e "path=/var/www"
```

## 8. Weryfikacja po odtworzeniu

### Checklist weryfikacji

- [ ] Sprawdź logi systemowe (`journalctl -xe`)
- [ ] Sprawdź status usług (`systemctl status`)
- [ ] Sprawdź SELinux (`getenforce`, `ausearch -m avc`)
- [ ] Sprawdź firewall (`firewall-cmd --list-all`)
- [ ] Przetestuj aplikację
- [ ] Sprawdź połączenie z bazą danych
- [ ] Zweryfikuj dane

### Komendy weryfikacyjne

```bash
# Status usług
systemctl status httpd mariadb php-fpm

# Test HTTP
curl -I http://localhost/

# Test bazy danych
mysql -e "SELECT COUNT(*) FROM webapp_db.users;"

# SELinux
getenforce
ausearch -m avc -ts recent
```

## 9. Rollback

Jeśli restore się nie powiódł:

```bash
# Przywróć z pre-restore backupu
tar xzf /tmp/pre-restore-www.tar.gz -C /

# Lub dla bazy danych
gunzip -c /tmp/pre-restore-webapp_db.sql.gz | mysql webapp_db
```

## 10. Dokumentacja incydentu

Po każdym restore wypełnij:

| Pole | Wartość |
|------|---------|
| Data/czas incydentu | |
| Data/czas restore | |
| Zakres restore | |
| Punkt odtworzenia | |
| RTO faktyczny | |
| RPO faktyczny | |
| Problemy napotkane | |
| Wnioski | |
