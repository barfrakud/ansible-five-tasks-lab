# SIEM Guide (Loki + Promtail)

## 1. Architektura

```
┌─────────────────────────────────────────────────────────────────┐
│                    Security Server (node5)                       │
│                                                                 │
│  ┌─────────────┐    ┌─────────────┐    ┌─────────────┐         │
│  │    Loki     │◄───│  Promtail   │    │   Grafana   │         │
│  │   :3100     │    │  (agents)   │    │   :3000     │         │
│  └─────────────┘    └─────────────┘    └─────────────┘         │
│         │                                      │                │
│         └──────────────────────────────────────┘                │
│                      Query logs                                 │
└─────────────────────────────────────────────────────────────────┘
         ▲                    ▲                    ▲
         │                    │                    │
    ┌────┴────┐          ┌────┴────┐          ┌────┴────┐
    │  node1  │          │  node2  │          │  node3  │
    │Promtail │          │Promtail │          │Promtail │
    └─────────┘          └─────────┘          └─────────┘
```

## 2. Loki - Komendy

### Sprawdź status
```bash
curl http://10.28.0.205:3100/ready
curl http://10.28.0.205:3100/metrics | head -20
```

### Query logs (LogQL)
```bash
# Wszystkie logi z node1
curl -G "http://10.28.0.205:3100/loki/api/v1/query" \
  --data-urlencode 'query={host="node1"}'

# Failed SSH logins
curl -G "http://10.28.0.205:3100/loki/api/v1/query" \
  --data-urlencode 'query={job="security"} |= "Failed password"'

# Logi z ostatniej godziny
curl -G "http://10.28.0.205:3100/loki/api/v1/query_range" \
  --data-urlencode 'query={job="security"}' \
  --data-urlencode 'start='$(date -d '1 hour ago' +%s)'000000000'
```

## 3. LogQL - Język zapytań

### Podstawowe selektory
```logql
{job="security"}                    # Wszystkie logi security
{host="node1"}                      # Logi z node1
{job="apache", type="error"}        # Apache error logs
```

### Filtry
```logql
{job="security"} |= "Failed"        # Zawiera "Failed"
{job="security"} != "Accepted"      # Nie zawiera "Accepted"
{job="security"} |~ "Failed|Error"  # Regex match
```

### Parsowanie
```logql
{job="security"} | pattern `<_> <_> <_> sshd[<_>]: <message>`
```

### Agregacje
```logql
# Liczba logów per host
count_over_time({job="security"}[1h]) by (host)

# Rate błędów
rate({job="security"} |= "error"[5m])
```

## 4. Promtail - Konfiguracja

### Sprawdź status agenta
```bash
curl http://localhost:9080/targets
curl http://localhost:9080/metrics
```

### Konfiguracja (/etc/promtail/promtail-config.yml)
```yaml
scrape_configs:
  - job_name: security
    static_configs:
      - targets:
          - localhost
        labels:
          job: security
          host: {{ ansible_hostname }}
          __path__: /var/log/secure
```

## 5. Grafana - Dashboards

### Dostęp
- URL: http://10.28.0.205:3000
- User: admin
- Password: (z vault)

### Przykładowe panele

#### Failed SSH Logins
```logql
count_over_time({job="security"} |= "Failed password"[5m])
```

#### Top talkers
```logql
topk(10, count_over_time({job="security"}[1h]) by (host))
```

## 6. Alerting

### Przykładowa reguła (Loki)
```yaml
groups:
  - name: security
    rules:
      - alert: HighFailedLogins
        expr: |
          count_over_time({job="security"} |= "Failed password"[5m]) > 10
        for: 1m
        labels:
          severity: warning
        annotations:
          summary: "High number of failed logins"
```

## 7. Troubleshooting

### Loki nie odbiera logów
```bash
# Sprawdź czy Promtail działa
systemctl status promtail

# Sprawdź logi Promtail
journalctl -u promtail -f

# Sprawdź connectivity
curl http://10.28.0.205:3100/ready
```

### Brak logów w Grafana
```bash
# Sprawdź datasource
curl http://localhost:3000/api/datasources

# Test query
curl -G "http://localhost:3100/loki/api/v1/query" \
  --data-urlencode 'query={job="security"}'
```

## 8. Retencja

Domyślna retencja: 30 dni

Zmiana w `/etc/loki/loki-config.yml`:
```yaml
limits_config:
  retention_period: 720h  # 30 dni
```
