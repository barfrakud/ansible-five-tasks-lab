# Lynis Guide

## 1. Wprowadzenie

Lynis to narzędzie do audytu bezpieczeństwa systemów Linux. Generuje Hardening Index (0-100) i rekomendacje.

## 2. Podstawowe komendy

### Pełny audyt
```bash
sudo lynis audit system
```

### Szybki audyt (bez pauzy)
```bash
sudo lynis audit system --quick
```

### Audyt z zapisem do pliku
```bash
sudo lynis audit system \
  --cronjob \
  --report-file /var/log/lynis/report.dat \
  --log-file /var/log/lynis/lynis.log
```

## 3. Interpretacja wyników

### Hardening Index

| Zakres | Ocena | Opis |
|--------|-------|------|
| 0-49 | Słaby | Pilne działania wymagane |
| 50-69 | Podstawowy | Wymaga poprawy |
| 70-79 | Dobry | Akceptowalny poziom |
| 80-89 | Bardzo dobry | Solidne zabezpieczenia |
| 90-100 | Doskonały | Wzorcowy hardening |

### Typy wyników
- **Warnings** - Problemy wymagające uwagi
- **Suggestions** - Rekomendacje do rozważenia
- **Hardening** - Punkty wpływające na index

## 4. Analiza raportu

### Wyciągnij Hardening Index
```bash
grep "hardening_index" /var/log/lynis/report.dat | cut -d= -f2
```

### Lista ostrzeżeń
```bash
grep "^warning\[\]" /var/log/lynis/report.dat
```

### Lista sugestii
```bash
grep "^suggestion\[\]" /var/log/lynis/report.dat
```

### Szczegóły testu
```bash
grep "test_name" /var/log/lynis/report.dat
```

## 5. Typowe sugestie i rozwiązania

### AUTH-9286: Configure password hashing rounds
```bash
# /etc/login.defs
SHA_CRYPT_MIN_ROUNDS 5000
SHA_CRYPT_MAX_ROUNDS 10000
```

### FILE-6310: Disable USB storage
```bash
# /etc/modprobe.d/disable-usb.conf
install usb-storage /bin/true
```

### KRNL-5820: Enable sysctl hardening
```bash
# Zastosuj playbook kernel-hardening
ansible-playbook playbooks/30-kernel-hardening.yml
```

### SSH-7408: Harden SSH configuration
```bash
# Zastosuj playbook ssh-hardening
ansible-playbook playbooks/33-ssh-hardening.yml
```

## 6. Automatyzacja z Ansible

### Uruchomienie audytu
```bash
cd project-05-security-hardening/ansible
ansible-playbook playbooks/23-lynis-audit.yml
```

### Porównanie wyników
```bash
# Na każdym hoście
grep "hardening_index" /var/log/lynis/report-*.dat | tail -5
```

## 7. Cele dla projektu

| Serwer | Cel minimalny | Cel optymalny |
|--------|---------------|---------------|
| node1 (Web) | 70 | 85 |
| node2 (DB) | 75 | 90 |
| node3 (Monitoring) | 70 | 85 |
| node4 (Backup) | 75 | 90 |
| node5 (Security) | 80 | 90 |

## 8. Best Practices

1. **Baseline** - Wykonaj audyt przed hardening
2. **Dokumentuj** - Zapisuj wyniki każdego audytu
3. **Priorytetyzuj** - Najpierw warnings, potem suggestions
4. **Testuj** - Każda zmiana może wpłynąć na funkcjonalność
5. **Regularność** - Codzienny audyt via cron
