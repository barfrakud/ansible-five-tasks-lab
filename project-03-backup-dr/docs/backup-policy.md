# Polityka Backupu

## 1. Przegląd

Ten dokument definiuje politykę backupu dla infrastruktury laboratoryjnej zgodną z zasadą **3-2-1**.

## 2. Zasada 3-2-1

| Zasada | Implementacja |
|--------|---------------|
| **3 kopie danych** | Produkcja + Backup Server + Offsite (opcjonalnie) |
| **2 różne media** | Dyski lokalne + Cloud/NFS (opcjonalnie) |
| **1 kopia offsite** | Replikacja do zdalnej lokalizacji (opcjonalnie) |

## 3. Strategia retencji (Grandfather-Father-Son)

### Daily Backups (Son)
- **Częstotliwość**: Codziennie o 02:00
- **Retencja**: 7 dni
- **Typ**: Incremental (rsync z hardlinks)

### Weekly Backups (Father)
- **Częstotliwość**: Niedziela o 03:00
- **Retencja**: 4 tygodnie
- **Typ**: Full backup

### Monthly Backups (Grandfather)
- **Częstotliwość**: 1. dzień miesiąca o 04:00
- **Retencja**: 12 miesięcy
- **Typ**: Full backup + archiwum

## 4. Typy backupów

### 4.1 Backup plików

| Serwer | Ścieżki | Priorytet |
|--------|---------|-----------|
| node1 (Web) | `/etc`, `/var/www`, `/opt/app`, `/home` | Wysoki |
| node3 (Monitoring) | `/etc`, `/opt/prometheus`, `/var/lib/grafana` | Średni |

### 4.2 Backup baz danych

| Baza | Typ | Częstotliwość |
|------|-----|---------------|
| webapp_db | MariaDB | Codziennie 02:30 |
| mysql | MariaDB | Codziennie 02:30 |

## 5. RTO i RPO

| Metryka | Wartość | Opis |
|---------|---------|------|
| **RTO** | 4 godziny | Maksymalny czas odtworzenia |
| **RPO** | 24 godziny | Maksymalna utrata danych |

## 6. Weryfikacja backupów

- **Automatyczna**: Codziennie o 06:00
- **Sprawdzane**: Wiek, rozmiar, integralność
- **Alerty**: Email przy błędach

## 7. Harmonogram

| Czas | Zadanie |
|------|---------|
| 02:00 | Backup plików (daily) |
| 02:30 | Backup baz danych |
| 03:00 | Backup weekly (niedziela) |
| 04:00 | Backup monthly (1. dzień) |
| 05:00 | Cleanup starych backupów |
| 06:00 | Weryfikacja backupów |
| 07:00 | Raport dzienny |

## 8. Odpowiedzialności

| Rola | Odpowiedzialność |
|------|------------------|
| Administrator | Konfiguracja, monitoring, testy DR |
| System | Automatyczne wykonywanie backupów |
| Alerting | Powiadomienia o błędach |

## 9. Przegląd polityki

Polityka powinna być przeglądana:
- Kwartalnie
- Po każdej poważnej zmianie infrastruktury
- Po każdym incydencie wymagającym restore
