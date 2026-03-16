# Rozwiązywanie problemów

## Diagnostyka ogólna

### Sprawdzenie statusu usług

```bash
# Na monitoring server (node3)
ssh ansible@10.28.0.203
sudo systemctl status prometheus
sudo systemctl status grafana-server
sudo systemctl status alertmanager
sudo systemctl status node_exporter

# Na monitorowanych serwerach
ssh ansible@10.28.0.201
sudo systemctl status node_exporter
```

### Sprawdzenie logów

```bash
# Prometheus
sudo journalctl -u prometheus -f

# Grafana
sudo journalctl -u grafana-server -f
sudo tail -f /var/log/grafana/grafana.log

# Alertmanager
sudo journalctl -u alertmanager -f

# Node Exporter
sudo journalctl -u node_exporter -f
```

---

## Problemy z Prometheus

### Prometheus nie startuje

**Objawy**: `systemctl status prometheus` pokazuje "failed"

**Najczęstsza przyczyna**: Błąd YAML w plikach reguł alertów

```bash
# Sprawdź logi
sudo journalctl -u prometheus --no-pager | tail -30
# Jeśli widzisz: "loading groups failed" lub "yaml: line X: found character that cannot start any token"
```

**Rozwiązanie**: Sprawdź pliki reguł:

```bash
# Walidacja reguł
promtool check rules /etc/prometheus/rules/*.yml

# Typowy problem: cudzysłowy w printf
# ŹLE:  description: "CPU is {{ printf "%.2f" $value }}%"
# DOBRZE: description: 'CPU is {{ printf "%.2f" $value }}%'
```

**Inne rozwiązania**:

1. **Sprawdź konfigurację**:
   ```bash
   promtool check config /etc/prometheus/prometheus.yml
   ```

2. **Sprawdź uprawnienia**:
   ```bash
   ls -la /etc/prometheus/
   ls -la /var/lib/prometheus/
   # Powinny należeć do prometheus:prometheus
   ```

3. **Sprawdź logi**:
   ```bash
   sudo journalctl -u prometheus --no-pager | tail -50
   ```

### Prometheus nie widzi targetów

**Objawy**: Targets w UI pokazują "DOWN"

**Rozwiązania**:

1. **Sprawdź czy Node Exporter działa na target**:
   ```bash
   ssh ansible@10.28.0.201 "curl localhost:9100/metrics | head -5"
   ```

2. **Sprawdź firewall na target**:
   ```bash
   ssh ansible@10.28.0.201 "sudo firewall-cmd --list-rich-rules"
   # Powinno być: rule family=ipv4 source address=10.28.0.203 port port=9100 protocol=tcp accept
   ```

3. **Sprawdź połączenie z Prometheus**:
   ```bash
   # Na monitoring server
   curl http://10.28.0.201:9100/metrics | head -5
   ```

4. **Sprawdź konfigurację scrape**:
   ```bash
   cat /etc/prometheus/prometheus.yml | grep -A 10 "job_name: 'node_exporter'"
   ```

### Brak danych w Prometheus

**Objawy**: Zapytania PromQL nie zwracają danych

**Rozwiązania**:

1. **Sprawdź czy dane są zbierane**:
   ```bash
   curl -s "http://localhost:9090/api/v1/query?query=up" | jq '.data.result'
   ```

2. **Sprawdź retention**:
   ```bash
   curl -s "http://localhost:9090/api/v1/status/runtimeinfo" | jq '.data.storageRetention'
   ```

3. **Sprawdź miejsce na dysku**:
   ```bash
   df -h /var/lib/prometheus/
   ```

---

## Problemy z Grafana

### Grafana nie startuje

**Objawy**: `systemctl status grafana-server` pokazuje "failed", w logach błąd o alerting

**Najczęstsza przyczyna**: Konflikt legacy i unified alerting

```bash
# Sprawdź logi
sudo journalctl -u grafana-server --no-pager | tail -20
# Jeśli widzisz: "legacy and unified alerting cannot both be enabled"
```

**Rozwiązanie**: W `/etc/grafana/grafana.ini` musi być:

```ini
[alerting]
enabled = false

[unified_alerting]
enabled = true
```

⚠️ **Grafana 10+ wymaga wyłączenia legacy alerting** - nie można mieć obu włączonych.

**Inne rozwiązania**:

1. **Sprawdź konfigurację**:
   ```bash
   sudo grafana-cli admin reset-admin-password admin
   ```

2. **Sprawdź uprawnienia**:
   ```bash
   ls -la /var/lib/grafana/
   ls -la /etc/grafana/
   ```

3. **Sprawdź port**:
   ```bash
   sudo ss -tlnp | grep 3000
   ```

### Grafana nie łączy się z Prometheus

**Objawy**: Dashboardy pokazują "No data"

**Rozwiązania**:

1. **Sprawdź datasource**:
   ```bash
   curl -u admin:password http://localhost:3000/api/datasources
   ```

2. **Test połączenia z Prometheus**:
   ```bash
   curl http://localhost:9090/api/v1/query?query=up
   ```

3. **Sprawdź konfigurację datasource**:
   ```bash
   cat /etc/grafana/provisioning/datasources/prometheus.yml
   ```

### Dashboardy nie są widoczne

**Rozwiązania**:

1. **Sprawdź provisioning**:
   ```bash
   cat /etc/grafana/provisioning/dashboards/default.yml
   ls -la /var/lib/grafana/dashboards/
   ```

2. **Sprawdź logi Grafana**:
   ```bash
   sudo grep -i "dashboard" /var/log/grafana/grafana.log | tail -20
   ```

---

## Problemy z Alertmanager

### Alertmanager nie startuje

**Rozwiązania**:

1. **Sprawdź konfigurację**:
   ```bash
   amtool check-config /etc/alertmanager/alertmanager.yml
   ```

2. **Sprawdź uprawnienia**:
   ```bash
   ls -la /etc/alertmanager/
   ls -la /var/lib/alertmanager/
   ```

### Alerty nie są wysyłane

**Rozwiązania**:

1. **Sprawdź aktywne alerty**:
   ```bash
   curl -s http://localhost:9093/api/v2/alerts | jq '.'
   ```

2. **Sprawdź silences**:
   ```bash
   curl -s http://localhost:9093/api/v2/silences | jq '.'
   ```

3. **Sprawdź routing**:
   ```bash
   amtool config routes show --config.file=/etc/alertmanager/alertmanager.yml
   ```

4. **Sprawdź konfigurację SMTP/Slack**:
   ```bash
   # Test SMTP
   curl -v telnet://smtp.gmail.com:587
   ```

---

## Problemy z Node Exporter

### Node Exporter nie startuje

**Rozwiązania**:

1. **Sprawdź binarkę**:
   ```bash
   /opt/node_exporter/node_exporter --version
   ```

2. **Sprawdź uprawnienia**:
   ```bash
   ls -la /opt/node_exporter/
   ```

3. **Uruchom ręcznie dla debugowania**:
   ```bash
   sudo -u node_exporter /opt/node_exporter/node_exporter --web.listen-address=:9100
   ```

### Node Exporter nie zwraca metryk

**Rozwiązania**:

1. **Sprawdź lokalnie**:
   ```bash
   curl localhost:9100/metrics | head -20
   ```

2. **Sprawdź collectors**:
   ```bash
   curl localhost:9100/metrics | grep "^# HELP" | head -20
   ```

---

## Problemy z Mailhog

### Mailhog nie startuje

**Rozwiązania**:

1. **Sprawdź binarkę**:
   ```bash
   /opt/mailhog/mailhog --version
   ```

2. **Sprawdź uprawnienia**:
   ```bash
   ls -la /opt/mailhog/
   ls -la /var/lib/mailhog/
   ```

3. **Sprawdź port**:
   ```bash
   sudo ss -tlnp | grep -E "1025|8025"
   ```

### Emaile nie pojawiają się w Mailhog

**Rozwiązania**:

1. **Sprawdź konfigurację Alertmanager**:
   ```bash
   cat /etc/alertmanager/alertmanager.yml | grep -A 5 "smtp"
   # Powinno być: smarthost: 'localhost:1025'
   ```

2. **Sprawdź czy Mailhog nasłuchuje**:
   ```bash
   curl -s http://localhost:8025/api/v2/messages | jq '.total'
   ```

3. **Wyślij testowy email**:
   ```bash
   # Wymaga pakietu mailx lub sendmail
   echo "Test" | mail -s "Test Alert" -S smtp=localhost:1025 test@example.com
   ```

4. **Sprawdź logi Mailhog**:
   ```bash
   sudo journalctl -u mailhog -f
   ```

---

## Problemy z firewall

### Porty są zablokowane

**Diagnostyka**:

```bash
# Sprawdź otwarte porty
sudo firewall-cmd --list-all

# Sprawdź rich rules
sudo firewall-cmd --list-rich-rules

# Test połączenia
nc -zv 10.28.0.203 9090
nc -zv 10.28.0.203 3000
nc -zv 10.28.0.201 9100
```

**Rozwiązania**:

```bash
# Otwórz port ręcznie (tymczasowo)
sudo firewall-cmd --add-port=9090/tcp

# Otwórz port permanentnie
sudo firewall-cmd --add-port=9090/tcp --permanent
sudo firewall-cmd --reload
```

---

## Problemy z Ansible

### Playbook nie działa

**Rozwiązania**:

1. **Sprawdź połączenie**:
   ```bash
   ansible all -m ping
   ```

2. **Uruchom z verbose**:
   ```bash
   ansible-playbook playbooks/site.yml -vvv
   ```

3. **Sprawdź inventory**:
   ```bash
   ansible-inventory --list
   ```

### Vault nie działa

**Rozwiązania**:

1. **Sprawdź plik z hasłem**:
   ```bash
   ls -la ~/.vault_pass
   cat ~/.vault_pass
   ```

2. **Sprawdź czy plik jest zaszyfrowany**:
   ```bash
   head -1 vault/secrets.yml
   # Powinno zaczynać się od: $ANSIBLE_VAULT;
   ```

3. **Odszyfruj ręcznie**:
   ```bash
   ansible-vault view vault/secrets.yml
   ```

---

## Przydatne komendy diagnostyczne

### Prometheus

```bash
# Status API
curl -s http://localhost:9090/api/v1/status/config | jq '.status'

# Aktywne targets
curl -s http://localhost:9090/api/v1/targets | jq '.data.activeTargets[] | {instance: .labels.instance, health: .health}'

# Aktywne alerty
curl -s http://localhost:9090/api/v1/alerts | jq '.data.alerts[] | {alertname: .labels.alertname, state: .state}'

# Reload konfiguracji
curl -X POST http://localhost:9090/-/reload
```

### Grafana

```bash
# Health check
curl http://localhost:3000/api/health

# Lista datasources
curl -u admin:password http://localhost:3000/api/datasources

# Lista dashboardów
curl -u admin:password http://localhost:3000/api/search
```

### Alertmanager

```bash
# Status
curl http://localhost:9093/api/v2/status

# Aktywne alerty
curl http://localhost:9093/api/v2/alerts

# Reload konfiguracji
curl -X POST http://localhost:9093/-/reload
```

---

## Resetowanie do stanu początkowego

Jeśli wszystko inne zawiedzie:

```bash
# Na monitoring server
sudo systemctl stop prometheus grafana-server alertmanager node_exporter mailhog

# Usuń dane
sudo rm -rf /var/lib/prometheus/*
sudo rm -rf /var/lib/grafana/*
sudo rm -rf /var/lib/alertmanager/*
sudo rm -rf /var/lib/mailhog/*

# Uruchom ponownie playbook
cd ~/project-02-monitoring-stack/ansible
ansible-playbook playbooks/site.yml
```
