# Plan implementacji: Projekt 02 — Monitoring Stack

**Data:** 2026-03-09
**Status:** Zrealizowany

---

## Co chcę osiągnąć

Wdrożyć kompletny stos monitoringu (Prometheus, Grafana, Alertmanager, Node Exporter, Apache Exporter, MySQL Exporter, Blackbox Exporter) na dedykowanym serwerze monitoringu (node3), monitorujący infrastrukturę z projektu 01.

## Po co to robię

- Nauka monitoringu infrastruktury (model pull-based)
- Nauka PromQL, dashboardów Grafana, alertów
- Demonstracja integracji z istniejącą infrastrukturą
- Portfolio — monitoring to must-have w każdym środowisku produkcyjnym

## Stan obecny

Infrastruktura z projektów 00-01 jest gotowa. Apache na node1, MariaDB na node2 — do monitorowania.

## Kroki implementacji

1. **Włączenie node3** — edycja config.yaml, `vagrant up node3`

2. **Rola `node_exporter`** (node1, node2, node3):
   - Metryki systemowe: CPU, RAM, dysk, sieć
   - Firewall: port 9100 tylko z node3

3. **Rola `apache_exporter`** (node1):
   - Metryki Apache: requesty, workers, uptime
   - Wymaga `mod_status` w Apache

4. **Rola `mysqld_exporter`** (node2):
   - Metryki MariaDB: queries, connections, replication
   - Dedykowany użytkownik DB z uprawnieniami PROCESS, REPLICATION CLIENT

5. **Rola `prometheus`** (node3):
   - Instalacja z binary (GitHub releases)
   - Konfiguracja scrape targets
   - Alert rules (CPU, RAM, dysk, usługi)

6. **Rola `grafana`** (node3):
   - Instalacja z RPM
   - Provisioning datasource (Prometheus)
   - Provisioning dashboardów (JSON)

7. **Rola `alertmanager`** (node3):
   - Routing alertów
   - Mailhog jako SMTP receiver (lab)

8. **Rola `blackbox_exporter`** (node3):
   - Monitoring HTTP stron (company, blog, shop)
   - Sprawdzanie kodu odpowiedzi i czasu

9. **Rola `mailhog`** (node3):
   - Przechwytywanie emaili alertów (UI na porcie 8025)

## Ryzyka

- Prometheus i Grafana wymagają dostępu do internetu przy instalacji
- Node Exporter musi być dostępny z node3 — firewall rich rules
- Grafana provisioning dashboardów — format JSON może być wrażliwy na wersję

## Kryteria zakończenia

- Wszystkie targets w Prometheus są "UP"
- Grafana wyświetla dashboardy z danymi
- Alert test (stress CPU) generuje email w Mailhog
- Blackbox Exporter monitoruje 3 strony WWW
- Playbook idempotentny
