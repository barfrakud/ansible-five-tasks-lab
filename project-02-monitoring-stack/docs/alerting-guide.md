# Przewodnik po alertach

## Architektura alertów

```
┌─────────────┐     ┌──────────────┐     ┌─────────────────┐
│  Prometheus │────▶│ Alertmanager │────▶│   Receivers     │
│  (rules)    │     │  (routing)   │     │ (email, slack)  │
└─────────────┘     └──────────────┘     └─────────────────┘
```

1. **Prometheus** - ewaluuje reguły alertów
2. **Alertmanager** - grupuje, routuje i wysyła powiadomienia
3. **Receivers** - kanały dostarczania (email, Slack, PagerDuty)

---

## Struktura reguły alertu

```yaml
groups:
  - name: node_alerts
    rules:
      - alert: HighCpuUsage           # Nazwa alertu
        expr: <promql_expression>      # Warunek (PromQL)
        for: 5m                        # Czas trwania przed firing
        labels:                        # Dodatkowe etykiety
          severity: warning
        annotations:                   # Opisy dla powiadomień
          summary: "High CPU on {{ $labels.instance }}"
          description: "CPU is {{ $value }}%"
```

### Kluczowe elementy

| Element | Opis |
|---------|------|
| `alert` | Unikalna nazwa alertu |
| `expr` | Wyrażenie PromQL zwracające wartość |
| `for` | Czas przez który warunek musi być spełniony |
| `labels` | Etykiety dodawane do alertu |
| `annotations` | Opisy używane w powiadomieniach |

---

## Stany alertu

| Stan | Opis |
|------|------|
| **Inactive** | Warunek nie jest spełniony |
| **Pending** | Warunek spełniony, ale `for` jeszcze nie minęło |
| **Firing** | Warunek spełniony przez czas `for` |

---

## Predefiniowane alerty w projekcie

### Node Alerts

| Alert | Severity | Warunek | For |
|-------|----------|---------|-----|
| `InstanceDown` | critical | `up == 0` | 1m |
| `HighCpuUsage` | warning | CPU > 80% | 5m |
| `CriticalCpuUsage` | critical | CPU > 95% | 2m |
| `LowMemory` | warning | Available < 20% | 5m |
| `CriticalMemory` | critical | Available < 10% | 2m |
| `DiskSpaceLow` | warning | Free < 20% | 5m |
| `DiskSpaceCritical` | critical | Free < 10% | 2m |
| `HighLoadAverage` | warning | Load1 > 2 | 10m |

---

## Konfiguracja Alertmanager

### Routing

Alertmanager routuje alerty do odpowiednich odbiorców na podstawie etykiet:

```yaml
route:
  group_by: ['alertname', 'instance']
  group_wait: 30s
  group_interval: 5m
  repeat_interval: 4h
  receiver: 'default'
  routes:
    - match:
        severity: critical
      receiver: 'critical'
```

### Parametry routingu

| Parametr | Opis |
|----------|------|
| `group_by` | Etykiety do grupowania alertów |
| `group_wait` | Czas oczekiwania na więcej alertów przed wysłaniem |
| `group_interval` | Czas między wysyłaniem nowych alertów w grupie |
| `repeat_interval` | Czas między powtórzeniami tego samego alertu |

---

## Konfiguracja odbiorców

### Email

```yaml
receivers:
  - name: 'email-alerts'
    email_configs:
      - to: 'admin@company.com'
        send_resolved: true
```

Wymagana konfiguracja SMTP w `global`:

```yaml
global:
  smtp_smarthost: 'smtp.gmail.com:587'
  smtp_from: 'alerts@company.com'
  smtp_auth_username: 'alerts@company.com'
  smtp_auth_password: 'app-password'
```

### Slack

```yaml
receivers:
  - name: 'slack-alerts'
    slack_configs:
      - api_url: 'https://hooks.slack.com/services/xxx/yyy/zzz'
        channel: '#alerts'
        send_resolved: true
        title: '{{ .Status | toUpper }}'
        text: >-
          {{ range .Alerts }}
          *Alert:* {{ .Annotations.summary }}
          *Severity:* {{ .Labels.severity }}
          {{ end }}
```

---

## Inhibition Rules

Reguły wyciszania pozwalają ukryć mniej ważne alerty gdy występują ważniejsze:

```yaml
inhibit_rules:
  - source_match:
      severity: 'critical'
    target_match:
      severity: 'warning'
    equal: ['alertname', 'instance']
```

**Efekt**: Gdy `HighCpuUsage` (critical) jest aktywny, `HighCpuUsage` (warning) dla tej samej instancji jest wyciszony.

---

## Silencing

Ręczne wyciszanie alertów (np. podczas planowanych prac):

### Przez UI

1. Otwórz Alertmanager: `http://10.28.0.203:9093`
2. Kliknij "Silences" → "New Silence"
3. Ustaw matchers (np. `instance="node1:9100"`)
4. Ustaw czas trwania
5. Dodaj komentarz

### Przez API

```bash
# Utwórz silence
curl -X POST http://10.28.0.203:9093/api/v2/silences \
  -H "Content-Type: application/json" \
  -d '{
    "matchers": [
      {"name": "instance", "value": "node1:9100", "isRegex": false}
    ],
    "startsAt": "2024-01-01T00:00:00Z",
    "endsAt": "2024-01-01T02:00:00Z",
    "createdBy": "admin",
    "comment": "Planned maintenance"
  }'
```

---

## Testowanie alertów

### Sprawdzenie reguł

```bash
# Na serwerze monitoringu
promtool check rules /etc/prometheus/rules/alert.rules.yml
```

### Sprawdzenie aktywnych alertów

```bash
# Przez API Prometheus
curl -s http://10.28.0.203:9090/api/v1/alerts | jq '.data.alerts'

# Przez API Alertmanager
curl -s http://10.28.0.203:9093/api/v2/alerts | jq '.'
```

### Symulacja alertu

```bash
# Wygeneruj obciążenie CPU na node1
ssh ansible@10.28.0.201 "stress --cpu 4 --timeout 600"
```

---

## Dobre praktyki

### Nazewnictwo

- Używaj PascalCase: `HighCpuUsage`, `DiskSpaceLow`
- Nazwa powinna opisywać problem, nie objaw

### Severity levels

| Level | Opis | Reakcja |
|-------|------|---------|
| `info` | Informacyjne | Brak natychmiastowej akcji |
| `warning` | Ostrzeżenie | Sprawdź w godzinach pracy |
| `critical` | Krytyczne | Natychmiastowa reakcja |

### Wartość `for`

- Zbyt krótka → fałszywe alarmy
- Zbyt długa → opóźniona reakcja
- Rekomendacja: 2-5 minut dla critical, 5-15 minut dla warning

### Annotations

Zawsze dodawaj:
- `summary` - krótki opis (1 linia)
- `description` - szczegóły z wartościami

```yaml
annotations:
  summary: "High CPU on {{ $labels.instance }}"
  description: "CPU usage is {{ printf \"%.2f\" $value }}% for more than 5 minutes."
```

---

## Rozwiązywanie problemów

### Alert nie jest wysyłany

1. Sprawdź czy alert jest w stanie "firing" w Prometheus
2. Sprawdź routing w Alertmanager
3. Sprawdź konfigurację receivera
4. Sprawdź logi Alertmanager: `journalctl -u alertmanager`

### Alert jest wysyłany zbyt często

1. Zwiększ `repeat_interval`
2. Zwiększ `for` w regule
3. Dodaj `group_by` aby grupować podobne alerty

### Alert nie przechodzi do "firing"

1. Sprawdź czy warunek jest spełniony przez cały czas `for`
2. Sprawdź czy nie ma przerw w danych (gaps)
