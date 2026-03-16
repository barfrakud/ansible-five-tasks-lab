# PromQL Cheatsheet

## Podstawy PromQL

PromQL (Prometheus Query Language) to język zapytań używany do selekcji i agregacji danych z Prometheus.

---

## Typy danych

| Typ | Opis |
|-----|------|
| **Instant vector** | Zestaw serii czasowych z pojedynczą próbką dla każdej serii |
| **Range vector** | Zestaw serii czasowych z zakresem próbek dla każdej serii |
| **Scalar** | Pojedyncza wartość liczbowa |
| **String** | Wartość tekstowa (rzadko używana) |

---

## Selektory metryk

### Podstawowy selektor

```promql
# Wszystkie serie dla metryki
node_cpu_seconds_total

# Z konkretną etykietą
node_cpu_seconds_total{mode="idle"}

# Z wieloma etykietami
node_cpu_seconds_total{mode="idle", instance="node1:9100"}
```

### Operatory dopasowania etykiet

| Operator | Opis |
|----------|------|
| `=` | Dokładne dopasowanie |
| `!=` | Różne od |
| `=~` | Dopasowanie regex |
| `!~` | Niedopasowanie regex |

```promql
# Regex - wszystkie mode zaczynające się od "i"
node_cpu_seconds_total{mode=~"i.*"}

# Wszystkie instancje oprócz node1
node_cpu_seconds_total{instance!="node1:9100"}

# Wszystkie urządzenia sieciowe oprócz lo i docker
node_network_receive_bytes_total{device!~"lo|docker.*|br.*"}
```

---

## Range vectors

```promql
# Ostatnie 5 minut
node_cpu_seconds_total[5m]

# Ostatnia godzina
node_cpu_seconds_total[1h]

# Ostatni dzień
node_cpu_seconds_total[1d]
```

### Jednostki czasu

| Jednostka | Opis |
|-----------|------|
| `s` | sekundy |
| `m` | minuty |
| `h` | godziny |
| `d` | dni |
| `w` | tygodnie |
| `y` | lata |

---

## Funkcje agregujące

### Agregacja po etykietach

```promql
# Suma po wszystkich instancjach
sum(node_cpu_seconds_total)

# Suma grupowana po instancji
sum by(instance) (node_cpu_seconds_total)

# Suma bez etykiety mode
sum without(mode) (node_cpu_seconds_total)
```

### Popularne funkcje agregujące

| Funkcja | Opis |
|---------|------|
| `sum()` | Suma wartości |
| `avg()` | Średnia |
| `min()` | Minimum |
| `max()` | Maximum |
| `count()` | Liczba serii |
| `stddev()` | Odchylenie standardowe |
| `topk(k, ...)` | Top K serii |
| `bottomk(k, ...)` | Bottom K serii |

---

## Funkcje rate i irate

### rate() - średnia szybkość zmian

```promql
# Średnia szybkość zmian CPU w ostatnich 5 minutach
rate(node_cpu_seconds_total[5m])

# CPU usage w procentach
100 - (avg by(instance) (rate(node_cpu_seconds_total{mode="idle"}[5m])) * 100)
```

### irate() - natychmiastowa szybkość zmian

```promql
# Natychmiastowa szybkość (ostatnie 2 punkty)
irate(node_cpu_seconds_total[5m])
```

**Kiedy używać:**
- `rate()` - dla alertów i dashboardów (bardziej stabilna)
- `irate()` - dla wykresów w czasie rzeczywistym (bardziej responsywna)

---

## Przydatne zapytania

### CPU

```promql
# CPU usage (%) - wszystkie instancje
100 - (avg by(instance) (irate(node_cpu_seconds_total{mode="idle"}[5m])) * 100)

# CPU usage per core
100 - (irate(node_cpu_seconds_total{mode="idle"}[5m]) * 100)

# CPU usage by mode
sum by(mode) (irate(node_cpu_seconds_total[5m])) * 100
```

### Pamięć

```promql
# Użycie pamięci (%)
(1 - (node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes)) * 100

# Dostępna pamięć (GB)
node_memory_MemAvailable_bytes / 1024 / 1024 / 1024

# Pamięć używana przez bufory/cache
(node_memory_Buffers_bytes + node_memory_Cached_bytes) / 1024 / 1024 / 1024
```

### Dysk

```promql
# Użycie dysku (%) - root filesystem
(1 - (node_filesystem_avail_bytes{mountpoint="/"} / node_filesystem_size_bytes{mountpoint="/"})) * 100

# Wolne miejsce (GB)
node_filesystem_avail_bytes{mountpoint="/"} / 1024 / 1024 / 1024

# Disk I/O - read bytes/s
irate(node_disk_read_bytes_total[5m])

# Disk I/O - write bytes/s
irate(node_disk_written_bytes_total[5m])
```

### Sieć

```promql
# Network receive (bytes/s)
irate(node_network_receive_bytes_total{device!~"lo|docker.*"}[5m])

# Network transmit (bytes/s)
irate(node_network_transmit_bytes_total{device!~"lo|docker.*"}[5m])

# Network errors
irate(node_network_receive_errs_total[5m]) + irate(node_network_transmit_errs_total[5m])
```

### Load Average

```promql
# Load average 1/5/15 min
node_load1
node_load5
node_load15

# Load per CPU
node_load1 / count by(instance) (node_cpu_seconds_total{mode="idle"})
```

### Uptime

```promql
# Uptime w dniach
(time() - node_boot_time_seconds) / 86400
```

---

## Operatory

### Arytmetyczne

| Operator | Opis |
|----------|------|
| `+` | Dodawanie |
| `-` | Odejmowanie |
| `*` | Mnożenie |
| `/` | Dzielenie |
| `%` | Modulo |
| `^` | Potęgowanie |

### Porównania

| Operator | Opis |
|----------|------|
| `==` | Równe |
| `!=` | Różne |
| `>` | Większe |
| `<` | Mniejsze |
| `>=` | Większe lub równe |
| `<=` | Mniejsze lub równe |

```promql
# Instancje z CPU > 80%
100 - (avg by(instance) (irate(node_cpu_seconds_total{mode="idle"}[5m])) * 100) > 80

# Instancje z < 20% wolnej pamięci
(node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes) * 100 < 20
```

---

## Funkcje pomocnicze

### Czas

```promql
# Aktualny timestamp
time()

# Timestamp ostatniej próbki
timestamp(node_cpu_seconds_total)
```

### Etykiety

```promql
# Zmiana nazwy etykiety
label_replace(node_cpu_seconds_total, "host", "$1", "instance", "(.*):.*")

# Usunięcie etykiety
sum without(cpu) (node_cpu_seconds_total)
```

### Predykcja

```promql
# Przewidywany czas do wyczerpania dysku (sekundy)
predict_linear(node_filesystem_avail_bytes{mountpoint="/"}[1h], 4*3600)

# Czy dysk zapełni się w ciągu 4 godzin?
predict_linear(node_filesystem_avail_bytes{mountpoint="/"}[1h], 4*3600) < 0
```

---

## Przykłady alertów

```promql
# High CPU
100 - (avg by(instance) (irate(node_cpu_seconds_total{mode="idle"}[5m])) * 100) > 80

# Low memory
(node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes) * 100 < 20

# Disk almost full
(node_filesystem_avail_bytes{mountpoint="/"} / node_filesystem_size_bytes{mountpoint="/"}) * 100 < 15

# Instance down
up == 0

# High load
node_load1 > 2
```

---

## Dobre praktyki

1. **Używaj `rate()` zamiast `irate()` dla alertów** - bardziej stabilne
2. **Grupuj po `instance`** - aby widzieć dane per serwer
3. **Filtruj niepotrzebne etykiety** - używaj `without()` lub `by()`
4. **Używaj nawiasów** - dla czytelności złożonych zapytań
5. **Testuj zapytania** - przed dodaniem do alertów
