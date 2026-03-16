# Jak działa Projekt 02: Monitoring Stack

## 1. Architektura systemu monitoringu

### Model Pull-based

Prometheus używa modelu **pull-based**, co oznacza, że sam odpytuje (scrapuje) metryki z monitorowanych serwisów:

```
┌─────────────────────────────────────────────────────────────────────────┐
│                         Prometheus (node3)                              │
│                                                                         │
│   ┌─────────────────────────────────────────────────────────────────┐   │
│   │                    Scrape Manager                                │   │
│   │                                                                  │   │
│   │   Co 15 sekund:                                                  │   │
│   │   1. Pobierz listę targets z prometheus.yml                      │   │
│   │   2. Dla każdego target:                                         │   │
│   │      - HTTP GET http://<target>:9100/metrics                     │   │
│   │      - Parsuj metryki w formacie Prometheus                      │   │
│   │      - Zapisz do TSDB z timestampem                              │   │
│   │                                                                  │   │
│   └─────────────────────────────────────────────────────────────────┘   │
│                              │                                          │
│                              ▼                                          │
│   ┌─────────────────────────────────────────────────────────────────┐   │
│   │                    Time Series Database (TSDB)                   │   │
│   │                                                                  │   │
│   │   node_cpu_seconds_total{instance="node1", mode="idle"} 12345.67 │   │
│   │   node_memory_MemAvailable_bytes{instance="node1"} 1073741824    │   │
│   │   ...                                                            │   │
│   └─────────────────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────────────────┘
            │                           │                    │
            │ HTTP GET :9100/metrics    │                    │
            ▼                           ▼                    ▼
     ┌──────────────┐           ┌──────────────┐      ┌──────────────┐
     │    node1     │           │    node2     │      │    node3     │
     │ Node Exporter│           │ Node Exporter│      │ Node Exporter│
     └──────────────┘           └──────────────┘      └──────────────┘
```

### Dlaczego Pull-based?

| Aspekt | Pull (Prometheus) | Push (np. Graphite) |
|--------|-------------------|---------------------|
| **Kontrola** | Prometheus decyduje kiedy pobierać | Agent decyduje kiedy wysyłać |
| **Wykrywanie awarii** | Brak odpowiedzi = target down | Brak danych = niejednoznaczne |
| **Skalowanie** | Łatwe dodawanie targetów | Wymaga konfiguracji agentów |
| **Firewall** | Prometheus musi mieć dostęp do targetów | Targety muszą mieć dostęp do serwera |

---

## 2. Komponenty systemu

### 2.1 Node Exporter

Node Exporter to agent zbierający metryki systemowe z serwera Linux.

**Jak działa:**

1. Uruchamia się jako usługa systemd
2. Nasłuchuje na porcie 9100
3. Przy każdym zapytaniu HTTP GET `/metrics`:
   - Czyta dane z `/proc`, `/sys` i innych źródeł systemowych
   - Formatuje je jako metryki Prometheus
   - Zwraca jako tekst

**Przykład odpowiedzi `/metrics`:**

```
# HELP node_cpu_seconds_total Seconds the CPUs spent in each mode.
# TYPE node_cpu_seconds_total counter
node_cpu_seconds_total{cpu="0",mode="idle"} 12345.67
node_cpu_seconds_total{cpu="0",mode="system"} 234.56
node_cpu_seconds_total{cpu="0",mode="user"} 567.89

# HELP node_memory_MemTotal_bytes Memory information field MemTotal_bytes.
# TYPE node_memory_MemTotal_bytes gauge
node_memory_MemTotal_bytes 2.097152e+09

# HELP node_memory_MemAvailable_bytes Memory information field MemAvailable_bytes.
# TYPE node_memory_MemAvailable_bytes gauge
node_memory_MemAvailable_bytes 1.073741824e+09
```

**Collectors:**

Node Exporter ma wiele "collectors" - modułów zbierających różne typy metryk:

| Collector | Źródło | Metryki |
|-----------|--------|---------|
| `cpu` | `/proc/stat` | Czas CPU per core/mode |
| `meminfo` | `/proc/meminfo` | RAM, swap, buffers, cache |
| `filesystem` | `/proc/mounts` | Użycie dysków |
| `diskstats` | `/proc/diskstats` | I/O dysków |
| `netdev` | `/proc/net/dev` | Ruch sieciowy |
| `loadavg` | `/proc/loadavg` | Load average |
| `systemd` | D-Bus | Status usług systemd |

---

### 2.2 Apache Exporter

Apache Exporter zbiera metryki z modułu `mod_status` Apache.

**Jak działa:**

1. Apache musi mieć włączony `mod_status` z endpointem `/server-status?auto`
2. Apache Exporter odpytuje ten endpoint
3. Parsuje dane i udostępnia jako metryki Prometheus na porcie 9117

**Przykład odpowiedzi `/metrics`:**

```
# HELP apache_accesses_total Total number of accesses
# TYPE apache_accesses_total counter
apache_accesses_total 12345

# HELP apache_workers Workers status
# TYPE apache_workers gauge
apache_workers{state="busy"} 5
apache_workers{state="idle"} 95

# HELP apache_cpuload CPU load
# TYPE apache_cpuload gauge
apache_cpuload 0.25
```

**Dostępne metryki:**

| Metryka | Typ | Opis |
|---------|-----|------|
| `apache_up` | gauge | Status Apache (1=UP, 0=DOWN) |
| `apache_accesses_total` | counter | Całkowita liczba requestów |
| `apache_sent_kilobytes_total` | counter | Wysłane dane w KB |
| `apache_cpuload` | gauge | Obciążenie CPU przez Apache |
| `apache_workers{state}` | gauge | Liczba workerów (busy/idle) |
| `apache_uptime_seconds_total` | counter | Czas działania Apache |

---

### 2.3 MySQL Exporter

MySQL Exporter zbiera metryki z bazy danych MariaDB/MySQL.

**Jak działa:**

1. Exporter łączy się z bazą danych jako dedykowany użytkownik
2. Wykonuje zapytania `SHOW GLOBAL STATUS`, `SHOW VARIABLES`, etc.
3. Udostępnia metryki na porcie 9104

**Konfiguracja użytkownika MySQL:**

```sql
CREATE USER 'exporter'@'localhost' IDENTIFIED BY 'password';
GRANT PROCESS, REPLICATION CLIENT, SELECT ON *.* TO 'exporter'@'localhost';
```

**Dostępne metryki:**

| Metryka | Typ | Opis |
|---------|-----|------|
| `mysql_up` | gauge | Status MySQL (1=UP, 0=DOWN) |
| `mysql_global_status_queries` | counter | Całkowita liczba zapytań |
| `mysql_global_status_threads_connected` | gauge | Aktywne połączenia |
| `mysql_global_status_slow_queries` | counter | Wolne zapytania |
| `mysql_global_status_bytes_received` | counter | Odebrane dane |
| `mysql_global_status_bytes_sent` | counter | Wysłane dane |

---

### 2.4 Blackbox Exporter

Blackbox Exporter monitoruje dostępność usług zewnętrznych (HTTP, HTTPS, TCP, ICMP).

**Jak działa:**

```
┌─────────────────────────────────────────────────────────────────────────┐
│                           Prometheus                                     │
│                                                                          │
│   scrape_config:                                                         │
│     - job_name: 'blackbox_http'                                          │
│       params:                                                            │
│         module: [http_2xx]                                               │
│       static_configs:                                                    │
│         - targets:                                                       │
│           - http://company.lab.local                                     │
│           - http://blog.lab.local                                        │
│           - http://shop.lab.local                                        │
│       relabel_configs:                                                   │
│         - target_label: __param_target                                   │
│         - target_label: instance                                         │
│         - target_label: __address__                                      │
│           replacement: localhost:9115  # Blackbox Exporter               │
│                                                                          │
└─────────────────────────────────────────────────────────────────────────┘
         │
         │ GET /probe?target=http://blog.lab.local&module=http_2xx
         ▼
┌─────────────────────────────────────────────────────────────────────────┐
│                       Blackbox Exporter (:9115)                          │
│                                                                          │
│   1. Otrzymuje request od Prometheus                                     │
│   2. Wykonuje HTTP GET do http://blog.lab.local                          │
│   3. Mierzy czas odpowiedzi, status code, SSL, etc.                      │
│   4. Zwraca metryki do Prometheus                                        │
│                                                                          │
└─────────────────────────────────────────────────────────────────────────┘
         │
         │ HTTP GET
         ▼
┌─────────────────────────────────────────────────────────────────────────┐
│                    Target: http://blog.lab.local                         │
│                           (node1 - Apache)                               │
└─────────────────────────────────────────────────────────────────────────┘
```

**Dostępne metryki:**

| Metryka | Typ | Opis |
|---------|-----|------|
| `probe_success` | gauge | 1 = sukces, 0 = błąd |
| `probe_http_status_code` | gauge | Kod HTTP (200, 404, 500...) |
| `probe_http_duration_seconds` | gauge | Czas odpowiedzi |
| `probe_ssl_earliest_cert_expiry` | gauge | Wygaśnięcie certyfikatu SSL |

**Monitorowane strony z project-01:**

| Strona | URL | Baza danych |
|--------|-----|-------------|
| Company | http://company.lab.local | - |
| Blog | http://blog.lab.local | blog_db |
| Shop | http://shop.lab.local | shop_db |

---

### 2.5 Prometheus

Prometheus to serce systemu monitoringu - zbiera, przechowuje i umożliwia odpytywanie metryk.

**Komponenty Prometheus:**

```
┌─────────────────────────────────────────────────────────────────────────┐
│                           Prometheus                                    │
│                                                                         │
│  ┌─────────────────┐  ┌─────────────────┐  ┌─────────────────┐          │
│  │  Scrape Manager │  │   Rule Manager  │  │   Alertmanager  │          │
│  │                 │  │                 │  │    Notifier     │          │
│  │  - Targets      │  │  - Recording    │  │                 │          │
│  │  - Intervals    │  │  - Alerting     │  │  - Send alerts  │          │
│  └────────┬────────┘  └────────┬────────┘  └────────┬────────┘          │
│           │                    │                    │                   │
│           ▼                    ▼                    ▼                   │
│  ┌─────────────────────────────────────────────────────────────────┐    │
│  │                    Time Series Database (TSDB)                   │    │
│  │                                                                  │    │
│  │   - Przechowuje serie czasowe                                    │    │
│  │   - Kompresja danych                                             │    │
│  │   - Retention (domyślnie 15 dni)                                 │    │
│  └─────────────────────────────────────────────────────────────────┘    │
│           │                                                             │
│           ▼                                                             │
│  ┌─────────────────────────────────────────────────────────────────┐    │
│  │                         PromQL Engine                            │    │
│  │                                                                  │    │
│  │   - Parsowanie zapytań                                           │    │
│  │   - Wykonywanie agregacji                                        │    │
│  │   - Zwracanie wyników                                            │    │
│  └─────────────────────────────────────────────────────────────────┘    │
│           │                                                             │
│           ▼                                                             │
│  ┌─────────────────────────────────────────────────────────────────┐    │
│  │                         HTTP API / Web UI                        │    │
│  │                                                                  │    │
│  │   - /api/v1/query                                                │    │
│  │   - /api/v1/targets                                              │    │
│  │   - /graph (Web UI)                                              │    │
│  └─────────────────────────────────────────────────────────────────┘    │
└─────────────────────────────────────────────────────────────────────────┘
```

**Konfiguracja Prometheus (`prometheus.yml`):**

```yaml
global:
  scrape_interval: 15s      # Jak często scrapować
  evaluation_interval: 15s  # Jak często ewaluować reguły

scrape_configs:
  - job_name: 'node_exporter'
    static_configs:
      - targets:
          - '10.28.0.201:9100'
          - '10.28.0.202:9100'
          - '10.28.0.203:9100'
```

**Typy metryk:**

| Typ | Opis | Przykład |
|-----|------|----------|
| **Counter** | Wartość rosnąca (resetuje się przy restarcie) | `node_cpu_seconds_total` |
| **Gauge** | Wartość może rosnąć i maleć | `node_memory_MemAvailable_bytes` |
| **Histogram** | Rozkład wartości w bucketach | `http_request_duration_seconds` |
| **Summary** | Podobne do histogram, ale z kwantylami | `go_gc_duration_seconds` |

---

### 2.6 Grafana

Grafana to narzędzie do wizualizacji danych z Prometheus (i innych źródeł).

**Jak działa:**

1. Użytkownik otwiera dashboard w przeglądarce
2. Grafana wysyła zapytania PromQL do Prometheus
3. Prometheus zwraca dane
4. Grafana renderuje wykresy

```
┌─────────────┐     ┌─────────────┐     ┌─────────────┐
│  Przeglądarka│────▶│   Grafana   │────▶│  Prometheus │
│             │◀────│   :3000     │◀────│    :9090    │
│  Dashboard  │     │             │     │             │
└─────────────┘     └─────────────┘     └─────────────┘
      │                   │                   │
      │ HTTP              │ HTTP              │ PromQL
      │ (HTML/JS)         │ (JSON)            │ Query
```

**Provisioning:**

Grafana może być automatycznie skonfigurowana przez pliki YAML:

```
/etc/grafana/provisioning/
├── datasources/
│   └── prometheus.yml    # Definicja źródła danych
└── dashboards/
    └── default.yml       # Gdzie szukać dashboardów
```

**Datasource provisioning:**

```yaml
apiVersion: 1
datasources:
  - name: Prometheus
    type: prometheus
    url: http://localhost:9090
    isDefault: true
```

---

### 2.7 Alertmanager

Alertmanager odbiera alerty z Prometheus i zarządza ich dostarczaniem.

**Przepływ alertów:**

```
┌─────────────────────────────────────────────────────────────────────────┐
│                           Prometheus                                    │
│                                                                         │
│   1. Ewaluacja reguł alertów (co 15s)                                   │
│      expr: node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes  │
│            * 100 < 20                                                   │
│                                                                         │
│   2. Jeśli warunek spełniony przez "for" czas → FIRING                  │
│                                                                         │
│   3. Wyślij alert do Alertmanager                                       │
└─────────────────────────────────────────────────────────────────────────┘
                              │
                              ▼ HTTP POST /api/v2/alerts
┌─────────────────────────────────────────────────────────────────────────┐
│                          Alertmanager                                   │
│                                                                         │
│   4. Grupowanie alertów (group_by: [alertname, instance])               │
│      - Czekaj group_wait (30s) na więcej alertów                        │
│                                                                         │
│   5. Routing (na podstawie etykiet)                                     │
│      - severity: critical → receiver: 'critical'                        │
│      - severity: warning → receiver: 'default'                          │
│                                                                         │
│   6. Inhibition (wyciszanie)                                            │
│      - Jeśli critical aktywny, wycisz warning                           │
│                                                                         │
│   7. Silencing (ręczne wyciszanie)                                      │
│      - Sprawdź czy alert nie jest wyciszony                             │
│                                                                         │
│   8. Wysłanie powiadomienia                                             │
│      - Email (do Mailhog w środowisku lab)                              │
│      - Slack, PagerDuty, Webhook (opcjonalnie)                          │
└─────────────────────────────────────────────────────────────────────────┘
                              │
                              ▼ SMTP localhost:1025
┌─────────────────────────────────────────────────────────────────────────┐
│                            Mailhog                                      │
│                                                                         │
│   - Przechwytuje wszystkie emaile wysłane przez Alertmanager            │
│   - Web UI na porcie 8025 do przeglądania emaili                        │
│   - Idealne do testowania alertów w środowisku laboratoryjnym           │
│                                                                         │
└─────────────────────────────────────────────────────────────────────────┘
```

---

### 2.8 Mailhog

Mailhog to lekki serwer SMTP do testowania wysyłania emaili. Przechwytuje wszystkie wiadomości i wyświetla je w przeglądarce.

**Dlaczego Mailhog?**

| Aspekt | Zewnętrzny SMTP | Mailhog |
|--------|-----------------|---------|
| **Konfiguracja** | Wymaga konta, hasła, app password | Zero konfiguracji |
| **Dostępność** | Wymaga internetu | Działa lokalnie |
| **Testowanie** | Emaile idą do prawdziwej skrzynki | Emaile widoczne w Web UI |
| **Bezpieczeństwo** | Ryzyko spamu przy błędnej konfiguracji | Bezpieczne - nic nie wychodzi |

**Jak działa:**

```
Alertmanager                    Mailhog                      Przeglądarka
     │                              │                              │
     │ SMTP localhost:1025          │                              │
     │ (email z alertem)            │                              │
     ├─────────────────────────────▶│                              │
     │                              │ Zapisz email                 │
     │                              │                              │
     │                              │◀─────────────────────────────┤
     │                              │ HTTP GET :8025               │
     │                              │                              │
     │                              ├─────────────────────────────▶│
     │                              │ Lista emaili (Web UI)        │
```

---

## 3. Struktura ról Ansible

### 3.1 Rola `node_exporter`

```
roles/node_exporter/
├── tasks/
│   ├── main.yml        # Punkt wejścia
│   ├── install.yml     # Pobieranie i instalacja binariów
│   ├── configure.yml   # Konfiguracja systemd
│   └── firewall.yml    # Otwieranie portu 9100
├── handlers/
│   └── main.yml        # Restart usługi
├── templates/
│   └── node_exporter.service.j2  # Unit file systemd
└── defaults/
    └── main.yml        # Domyślne zmienne
```

**Przepływ instalacji:**

1. **Tworzenie użytkownika systemowego** - `node_exporter` bez powłoki
2. **Pobieranie binariów** - z GitHub releases
3. **Rozpakowywanie** - do `/opt/node_exporter`
4. **Tworzenie unit file** - `/etc/systemd/system/node_exporter.service`
5. **Uruchamianie usługi** - `systemctl enable --now node_exporter`
6. **Konfiguracja firewall** - rich rule dla serwera monitoringu

**Kluczowy template - `node_exporter.service.j2`:**

```ini
[Unit]
Description=Prometheus Node Exporter
After=network-online.target

[Service]
Type=simple
User=node_exporter
ExecStart=/opt/node_exporter/node_exporter \
  --web.listen-address=0.0.0.0:9100 \
  --collector.textfile.directory=/var/lib/node_exporter/textfile_collector

[Install]
WantedBy=multi-user.target
```

---

### 3.2 Rola `prometheus`

```
roles/prometheus/
├── tasks/
│   ├── main.yml
│   ├── install.yml     # Pobieranie Prometheus
│   ├── configure.yml   # Konfiguracja
│   └── firewall.yml
├── handlers/
│   └── main.yml
├── templates/
│   ├── prometheus.yml.j2       # Główna konfiguracja
│   ├── prometheus.service.j2   # Unit file
│   └── alert.rules.yml.j2      # Reguły alertów
└── defaults/
    └── main.yml
```

**Kluczowy template - `prometheus.yml.j2`:**

```yaml
global:
  scrape_interval: {{ prometheus.scrape_interval }}

scrape_configs:
  - job_name: 'node_exporter'
    static_configs:
{% for host in groups['nodes'] %}
      - targets: ['{{ hostvars[host].ansible_host }}:9100']
        labels:
          instance: '{{ host }}'
{% endfor %}
```

**Jak działa pętla Jinja2:**

1. `groups['nodes']` - lista hostów z grupy `nodes` w inventory
2. `hostvars[host].ansible_host` - adres IP hosta
3. Generuje konfigurację dla każdego hosta dynamicznie

---

### 3.3 Rola `grafana`

```
roles/grafana/
├── tasks/
│   ├── main.yml
│   ├── install.yml       # Instalacja z repozytorium
│   ├── configure.yml     # Konfiguracja grafana.ini
│   ├── provisioning.yml  # Datasources i dashboardy
│   └── firewall.yml
├── handlers/
│   └── main.yml
├── templates/
│   ├── grafana.ini.j2
│   ├── datasources.yml.j2
│   └── dashboards.yml.j2
├── files/
│   └── dashboards/
│       ├── node-exporter.json
│       └── system-overview.json
└── defaults/
    └── main.yml
```

**Provisioning dashboardów:**

1. Plik `dashboards.yml.j2` wskazuje katalog z dashboardami
2. Pliki JSON są kopiowane do `/var/lib/grafana/dashboards/`
3. Grafana automatycznie importuje dashboardy przy starcie

**Dostępne dashboardy:**

| Dashboard | Plik | Opis |
|-----------|------|------|
| Node Exporter | `node-exporter.json` | Metryki systemowe (CPU, RAM, dysk) |
| System Overview | `system-overview.json` | Przegląd wszystkich serwerów |
| Apache Exporter | `apache-exporter.json` | Metryki Apache (requesty, workers) |

**Ważne:** Dashboardy używają stałego UID datasource (`PBFA97CFB590B2093`) który jest zdefiniowany w `datasources.yml.j2`. Dzięki temu dashboardy działają od razu po wdrożeniu.

---

### 3.4 Rola `apache_exporter`

```
roles/apache_exporter/
├── tasks/
│   └── main.yml        # Instalacja i konfiguracja
├── handlers/
│   └── main.yml        # Restart usługi
├── templates/
│   └── apache_exporter.service.j2
└── defaults/
    └── main.yml
```

**Wymagania:**
- Apache musi mieć włączony `mod_status`
- Endpoint `/server-status?auto` musi być dostępny

---

### 3.5 Rola `mysqld_exporter`

```
roles/mysqld_exporter/
├── tasks/
│   └── main.yml
├── handlers/
│   └── main.yml
├── templates/
│   ├── mysqld_exporter.service.j2
│   └── my.cnf.j2       # Credentials do MySQL
└── defaults/
    └── main.yml
```

**Kluczowe elementy:**
- Tworzy użytkownika MySQL `exporter` z minimalnymi uprawnieniami
- Credentials przechowywane w `/etc/mysqld_exporter/.my.cnf`

---

### 3.6 Rola `blackbox_exporter`

```
roles/blackbox_exporter/
├── tasks/
│   └── main.yml
├── handlers/
│   └── main.yml
├── templates/
│   ├── blackbox_exporter.service.j2
│   └── blackbox.yml.j2  # Konfiguracja modułów probe
└── defaults/
    └── main.yml
```

**Kluczowe elementy:**
- Dodaje wpisy `/etc/hosts` dla stron z project-01 (brak DNS w lab)
- Konfiguruje moduł `http_2xx` do sprawdzania dostępności HTTP

---

### 3.7 Rola `alertmanager`

```
roles/alertmanager/
├── tasks/
│   ├── main.yml
│   ├── install.yml
│   ├── configure.yml
│   └── firewall.yml
├── handlers/
│   └── main.yml
├── templates/
│   ├── alertmanager.yml.j2
│   └── alertmanager.service.j2
└── defaults/
    └── main.yml
```

---

### 3.8 Rola `mailhog`

```
roles/mailhog/
├── tasks/
│   ├── main.yml
│   ├── install.yml     # Pobieranie binary z GitHub
│   ├── configure.yml   # Konfiguracja systemd
│   └── firewall.yml    # Otwieranie portu 8025 (Web UI)
├── handlers/
│   └── main.yml
├── templates/
│   └── mailhog.service.j2
└── defaults/
    └── main.yml
```

**Kluczowe elementy:**

- **SMTP port 1025** - nasłuchuje tylko na localhost (bezpieczne)
- **HTTP port 8025** - Web UI dostępne z zewnątrz
- **Storage: maildir** - emaile zapisywane na dysku

---

## 4. Przepływ danych

### Od metryki do wykresu

```
1. Node Exporter czyta /proc/meminfo
   ↓
2. Formatuje jako metrykę:
   node_memory_MemAvailable_bytes 1073741824
   ↓
3. Prometheus scrapuje co 15s:
   GET http://node1:9100/metrics
   ↓
4. Prometheus zapisuje w TSDB:
   node_memory_MemAvailable_bytes{instance="node1"} @timestamp 1073741824
   ↓
5. Grafana wysyła zapytanie:
   (1 - node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes) * 100
   ↓
6. Prometheus oblicza i zwraca:
   {instance="node1"} 48.5
   ↓
7. Grafana renderuje wykres
```

### Od metryki do alertu (z Mailhog)

```
1. Prometheus ewaluuje regułę co 15s:
   node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes * 100 < 20
   ↓
2. Warunek spełniony → stan PENDING
   ↓
3. Po 5 minutach (for: 5m) → stan FIRING
   ↓
4. Prometheus wysyła alert do Alertmanager:
   POST http://localhost:9093/api/v2/alerts
   {
     "labels": {"alertname": "LowMemory", "instance": "node1", "severity": "warning"},
     "annotations": {"summary": "Low memory on node1"}
   }
   ↓
5. Alertmanager grupuje, routuje i wysyła email:
   SMTP localhost:1025 → Mailhog
   ↓
6. Mailhog przechwytuje email:
   - Zapisuje w /var/lib/mailhog/
   - Wyświetla w Web UI na porcie 8025
   ↓
7. Administrator sprawdza alert w przeglądarce:
   http://10.28.0.203:8025
```

---

## 5. Bezpieczeństwo

### Firewall

Node Exporter jest dostępny **tylko** z serwera monitoringu:

```bash
# Na node1/node2 - rich rule
firewall-cmd --add-rich-rule='rule family=ipv4 source address=10.28.0.203 port port=9100 protocol=tcp accept'
```

To oznacza:
- ✅ Prometheus (10.28.0.203) może odpytywać metryki
- ❌ Inne hosty nie mają dostępu

### Użytkownicy systemowi

Każdy komponent działa jako dedykowany użytkownik bez powłoki:

| Komponent | Użytkownik | Shell |
|-----------|------------|-------|
| Prometheus | `prometheus` | `/sbin/nologin` |
| Grafana | `grafana` | `/sbin/nologin` |
| Alertmanager | `alertmanager` | `/sbin/nologin` |
| Node Exporter | `node_exporter` | `/sbin/nologin` |
| Mailhog | `mailhog` | `/sbin/nologin` |

### Vault

Hasła są przechowywane w zaszyfrowanym pliku:

```bash
# Szyfrowanie
ansible-vault encrypt vault/secrets.yml

# Użycie w playbooku
vars_files:
  - ../vault/secrets.yml
```

---

## 6. Konfiguracja specjalna

### Grafana Unified Alerting

Grafana 10+ używa **Unified Alerting** zamiast legacy alerting. W konfiguracji musi być:

```ini
[alerting]
enabled = false

[unified_alerting]
enabled = true
```

⚠️ **Nie można mieć obu włączonych jednocześnie** - Grafana nie wystartuje.

### Prometheus - scrapowanie Grafany

Grafana wymaga autoryzacji do endpointu `/metrics`. W `prometheus.yml` dodajemy:

```yaml
- job_name: 'grafana'
  basic_auth:
    username: 'admin'
    password: '{{ vault_grafana_admin_password }}'
  static_configs:
    - targets: ['localhost:3000']
```

### Firewall - Rich Rules

Node Exporter jest dostępny tylko dla serwera Prometheus dzięki rich rules:

```bash
# Sprawdzenie rich rules (nie pokazują się w --list-ports)
firewall-cmd --list-rich-rules
# rule family="ipv4" source address="10.28.0.203" port port="9100" protocol="tcp" accept
```

---

## 7. Idempotentność

Playbooki są idempotentne - wielokrotne uruchomienie daje ten sam efekt:

```bash
# Pierwsze uruchomienie
ansible-playbook playbooks/site.yml
# changed=25

# Drugie uruchomienie
ansible-playbook playbooks/site.yml
# changed=0
```

**Jak to działa:**

1. **Sprawdzanie stanu** - przed każdą akcją Ansible sprawdza aktualny stan
2. **Warunkowe wykonanie** - akcja wykonuje się tylko jeśli potrzebna
3. **Handlery** - restart usługi tylko gdy konfiguracja się zmieniła

Przykład:

```yaml
- name: Check if Prometheus is already installed
  ansible.builtin.stat:
    path: "{{ prometheus.install_dir }}/prometheus"
  register: prometheus_binary

- name: Download Prometheus
  ansible.builtin.get_url:
    url: "https://github.com/.../prometheus-{{ version }}.tar.gz"
    dest: "/tmp/prometheus.tar.gz"
  when: not prometheus_binary.stat.exists  # Tylko jeśli nie zainstalowany
```

---

## 8. Rozszerzalność

### Dodawanie nowego serwera do monitoringu

1. **Dodaj host do inventory:**

```yaml
nodes:
  hosts:
    node4:
      ansible_host: 10.28.0.204
      node_role: application
```

2. **Uruchom playbook:**

```bash
ansible-playbook playbooks/site.yml
```

Prometheus automatycznie zacznie scrapować nowy host dzięki pętli Jinja2 w konfiguracji.

### Dodawanie nowego exportera

1. Utwórz nową rolę (np. `mysql_exporter`)
2. Dodaj do playbooka
3. Dodaj job do `prometheus.yml.j2`

---

## 9. Podsumowanie przepływu wdrożenia

```
┌─────────────────────────────────────────────────────────────────────────┐
│                    ansible-playbook playbooks/site.yml                  │
└─────────────────────────────────────────────────────────────────────────┘
                                    │
        ┌───────────────────────────┼───────────────────────────┐
        ▼                           ▼                           ▼
┌───────────────────┐     ┌───────────────────┐     ┌───────────────────┐
│  PLAY 1: nodes    │     │  PLAY 2: node1    │     │  PLAY 3: node2    │
│  (all nodes)      │     │  (webserver)      │     │  (database)       │
├───────────────────┤     ├───────────────────┤     ├───────────────────┤
│  node_exporter    │     │  apache_exporter  │     │  mysqld_exporter  │
│  - Metryki CPU    │     │  - Metryki Apache │     │  - Metryki MySQL  │
│  - Metryki RAM    │     │  - Requesty/s     │     │  - Queries/s      │
│  - Metryki dysk   │     │  - Workers        │     │  - Connections    │
└───────────────────┘     └───────────────────┘     └───────────────────┘
        │                           │                           │
        └───────────────────────────┼───────────────────────────┘
                                    ▼
                    ┌───────────────────────────────┐
                    │   PLAY 4: monitoring (node3)  │
                    ├───────────────────────────────┤
                    │   role: mailhog               │
                    │   role: blackbox_exporter     │
                    │     - Monitoring HTTP stron   │
                    │     - company.lab.local       │
                    │     - blog.lab.local          │
                    │     - shop.lab.local          │
                    │   role: prometheus            │
                    │   role: grafana               │
                    │     - Dashboard Node Exporter │
                    │     - Dashboard Apache        │
                    │   role: alertmanager          │
                    └───────────────────────────────┘
                                    │
                                    ▼
                    ┌───────────────────────────────┐
                    │   MONITORING STACK READY!     │
                    │                               │
                    │   Prometheus:   :9090         │
                    │   Grafana:      :3000         │
                    │   Alertmanager: :9093         │
                    │   Mailhog:      :8025         │
                    │                               │
                    │   Monitorowane:               │
                    │   • 3 serwery (node1-3)       │
                    │   • Apache (node1)            │
                    │   • MariaDB (node2)           │
                    │   • 3 strony HTTP             │
                    └───────────────────────────────┘
```
