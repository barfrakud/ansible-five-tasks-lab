# Learning Guide: Projekt 02 — Monitoring Stack (Prometheus & Grafana)

## 1. Co robimy i dlaczego

Masz działające serwery z projektu 01 — Apache serwuje strony, MariaDB przechowuje dane. Ale skąd wiesz, że serwer nie jest przeciążony? Że dysk się nie zapełnia? Że baza odpowiada wolno? Monitoring to oczy i uszy administratora — widzisz co się dzieje w infrastrukturze w czasie rzeczywistym i dostajesz alert zanim użytkownik zauważy problem.

---

## 2. Kluczowe koncepty

### Pull-based vs Push-based monitoring
**Analogia:**
- **Push-based** (np. Zabbix Agent) — każdy serwer sam wysyła dane do centrali. Jak pracownicy, którzy sami dzwonią do szefa z raportami
- **Pull-based** (Prometheus) — centrala sama odpytuje serwery w regularnych odstępach. Jak szef, który co 15 sekund sprawdza status każdego pracownika

Prometheus używa modelu **pull** — co 15 sekund wysyła HTTP GET do każdego exportera i zbiera metryki. Zalety:
- Prometheus wie od razu gdy serwer nie odpowiada (target DOWN)
- Łatwiej dodać nowy target (wystarczy zmienić config)
- Metryki są zawsze w jednolitym formacie

### Exporters — tłumacze metryk
**Analogia:** Exporter to jak tłumacz. Apache mówi po „apache'owsku" (mod_status), MariaDB po „mysql'owsku" (SHOW STATUS). Prometheus rozumie tylko jeden język (format metryk Prometheus). Exporter tłumaczy metryki z języka usługi na język Prometheus.

Exportery w projekcie:
| Exporter | Port | Co monitoruje | Skąd bierze dane |
|----------|------|---------------|-------------------|
| **Node Exporter** | 9100 | CPU, RAM, dysk, sieć | /proc, /sys |
| **Apache Exporter** | 9117 | Requesty, workers, uptime | mod_status |
| **MySQL Exporter** | 9104 | Queries, connections | SHOW STATUS |
| **Blackbox Exporter** | 9115 | Dostępność HTTP stron | HTTP probe |

### Prometheus — serce monitoringu
**Analogia:** Prometheus to jak centrum dowodzenia. Ma listę celów do obserwacji (targets), regularnie je odpytuje (scrape), przechowuje wyniki w bazie czasowej (TSDB) i sprawdza reguły alarmowe (alert rules).

Kluczowe elementy:
- **Scrape config** — lista targets (co i jak często odpytywać)
- **TSDB** — baza danych optymalizowana pod dane czasowe (time series)
- **PromQL** — język zapytań do metryk
- **Alert rules** — reguły: „jeśli CPU > 80% przez 5 minut → alarm"

```yaml
# prometheus.yml - scrape config
scrape_configs:
  - job_name: 'node'
    static_configs:
      - targets: ['node1:9100', 'node2:9100', 'node3:9100']
```

### PromQL — język zapytań
**Analogia:** PromQL to jak SQL dla metryk. Zamiast `SELECT * FROM users` piszesz `node_cpu_seconds_total{mode="idle"}`. Zamiast `GROUP BY` używasz `by(instance)`. Zamiast `AVG()` używasz `avg()`.

Przydatne zapytania:
```promql
# CPU usage (%) per serwer
100 - (avg by(instance) (irate(node_cpu_seconds_total{mode="idle"}[5m])) * 100)

# Wolna pamięć (%)
node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes * 100

# Wolne miejsce na dysku (%)
node_filesystem_avail_bytes{mountpoint="/"} / node_filesystem_size_bytes{mountpoint="/"} * 100

# Requesty Apache na sekundę
rate(apache_accesses_total[5m])

# Status stron (1=UP, 0=DOWN)
probe_success
```

### Grafana — wizualizacja
**Analogia:** Grafana to jak tablica rozdzielcza w samochodzie. Prometheus zbiera dane (silnik), ale ty patrzysz na prędkościomierz, obrotomierz i wskaźnik paliwa (dashboardy Grafana), nie na surowe liczby z czujników.

Kluczowe elementy:
- **Datasource** — skąd Grafana bierze dane (Prometheus)
- **Dashboard** — zestaw paneli z wykresami
- **Panel** — pojedynczy wykres z zapytaniem PromQL
- **Provisioning** — automatyczna konfiguracja datasources i dashboardów z plików (zamiast ręcznej konfiguracji przez UI)

### Alertmanager — reagowanie na problemy
**Analogia:** Prometheus wykrywa pożar (alert rule), ale to Alertmanager decyduje kogo powiadomić (routing), jak (email, Slack, PagerDuty) i czy nie powtarzać alarmu co 15 sekund (grouping, silencing).

Workflow alertów:
1. Prometheus ocenia alert rules co 15s
2. Jeśli warunek spełniony → alert przechodzi w PENDING
3. Po `for: 5m` → alert przechodzi w FIRING
4. Prometheus wysyła alert do Alertmanager
5. Alertmanager grupuje, filtruje i wysyła powiadomienie
6. W lab: Mailhog przechwytuje emaile (port 8025)

### Blackbox Exporter — monitoring „z zewnątrz"
**Analogia:** Node Exporter to lekarz, który bada pacjenta od wewnątrz (CPU, RAM). Blackbox Exporter to klient, który sprawdza czy sklep jest otwarty — wchodzi na stronę (HTTP probe) i mierzy czas odpowiedzi. Widzi to samo co użytkownik.

Monitoruje 3 strony z projektu 01:
- `http://company.lab.local` — czy odpowiada? Jaki kod HTTP? Ile trwa?
- `http://blog.lab.local` — j.w.
- `http://shop.lab.local` — j.w.

---

## 3. Co się dzieje krok po kroku

Po uruchomieniu `ansible-playbook playbooks/site.yml`:

### Na node1 i node2 (monitored nodes):
1. **Node Exporter** — instalacja binary, systemd service, firewall (9100 tylko z node3)
2. **Apache Exporter** (node1) — instalacja, konfiguracja mod_status, firewall (9117 tylko z node3)
3. **MySQL Exporter** (node2) — instalacja, użytkownik DB z PROCESS/REPLICATION CLIENT, firewall (9104 tylko z node3)

### Na node3 (monitoring server):
1. **Prometheus** — binary z GitHub, konfiguracja scrape targets, alert rules, systemd service
2. **Grafana** — RPM, provisioning datasource (Prometheus), provisioning dashboardów (JSON), admin password z vault
3. **Alertmanager** — binary, routing config (email → Mailhog), systemd service
4. **Blackbox Exporter** — HTTP probe config, targets (3 strony)
5. **Mailhog** — przechwytywanie emaili alertów, UI na porcie 8025
6. **Node Exporter** — metryki samego serwera monitoringu

---

## 4. Oczekiwany wynik

- `http://10.28.0.203:9090/targets` → wszystkie targets "UP" (zielone)
- `http://10.28.0.203:3000` → Grafana z dashboardami
- `http://10.28.0.203:9093` → Alertmanager status "ready"
- `http://10.28.0.203:8025` → Mailhog (emaile alertów)
- `probe_success` w Prometheus → 1 dla company, blog, shop
- `stress --cpu 4 --timeout 300` na node1 → alert FIRING → email w Mailhog

---

## 5. Dlaczego to ważne w produkcji

- **Proaktywność** — widzisz problem zanim użytkownik zadzwoni
- **Capacity planning** — trendy zużycia CPU/RAM/dysku pomagają planować rozbudowę
- **SLA** — Blackbox Exporter mierzy uptime stron (99.9% SLA)
- **Troubleshooting** — korelacja metryk (CPU spike + slow queries = problem z bazą)
- **Compliance** — audytorzy wymagają monitoringu infrastruktury
- **On-call** — Alertmanager integruje się z PagerDuty, OpsGenie, Slack

---

## 6. Co musisz umieć wytłumaczyć

1. Czym jest model pull-based i jak różni się od push-based?
2. Co to jest exporter i jakie exportery wdrożyłeś?
3. Jak działa scraping w Prometheus? (HTTP GET, co 15s, format metryk)
4. Napisz zapytanie PromQL: CPU usage, wolna pamięć, requesty na sekundę
5. Jak działa provisioning w Grafanie? (datasources, dashboardy z plików)
6. Jak działa routing alertów w Alertmanager? (grouping, receivers, routes)
7. Co to jest Blackbox Exporter i czym różni się od Node Exporter?
8. Jak ograniczyłeś dostęp do exporterów? (firewall rich rules — tylko z node3)
9. Dlaczego Mailhog zamiast prawdziwego SMTP? (lab environment, brak konfiguracji DNS/SMTP)

---

## 7. Najczęstsze błędy

1. **Target DOWN w Prometheus** — firewall blokuje port exportera. Sprawdź rich rules (dostęp tylko z node3)
2. **Grafana "No data"** — datasource nie skonfigurowany lub zły URL Prometheus
3. **mod_status niedostępny** — Apache Exporter wymaga `ExtendedStatus On` i dostępu do `/server-status`
4. **MySQL Exporter "Access denied"** — użytkownik DB musi mieć uprawnienia PROCESS, REPLICATION CLIENT
5. **Alert nie wysyła emaila** — sprawdź routing w Alertmanager i czy Mailhog działa
6. **Prometheus zjada dysk** — domyślna retencja 15 dni. Na lab OK, w produkcji trzeba planować
7. **Blackbox probe_success = 0** — Apache nie działa lub DNS (hosts file) nie rozwiązuje domeny na node3
