# OpenSCAP Guide

## 1. Wprowadzenie

OpenSCAP (Open Security Content Automation Protocol) to narzędzie do automatycznego skanowania zgodności z standardami bezpieczeństwa. Jest to implementacja open-source standardu SCAP opracowanego przez NIST.

### Dlaczego OpenSCAP?

- **Automatyzacja** - Skanowanie setek kontroli w minuty
- **Standaryzacja** - Profile oparte na CIS, NIST, DISA STIG
- **Raportowanie** - Generowanie raportów HTML/XML dla audytorów
- **Remediacja** - Automatyczne generowanie skryptów naprawczych

### Architektura w projekcie

```
┌─────────────────────────────────────────────────────────────────┐
│                    OpenSCAP w Project 05                        │
│                                                                 │
│  Ansible Control Node                                           │
│  ┌─────────────────────────────────────────────────────────┐   │
│  │ playbooks/20-openscap-install.yml  → Instalacja         │   │
│  │ playbooks/21-openscap-scan.yml     → Skanowanie         │   │
│  │ roles/openscap/                    → Rola Ansible       │   │
│  └─────────────────────────────────────────────────────────┘   │
│                           │                                     │
│                           ▼                                     │
│  ┌─────────┐  ┌─────────┐  ┌─────────┐  ┌─────────┐  ┌───────┐ │
│  │  node1  │  │  node2  │  │  node3  │  │  node4  │  │ node5 │ │
│  │ OpenSCAP│  │ OpenSCAP│  │ OpenSCAP│  │ OpenSCAP│  │OpenSCAP│ │
│  │ Scanner │  │ Scanner │  │ Scanner │  │ Scanner │  │Scanner │ │
│  └────┬────┘  └────┬────┘  └────┬────┘  └────┬────┘  └───┬───┘ │
│       │            │            │            │           │      │
│       └────────────┴────────────┴────────────┴───────────┘      │
│                           │                                     │
│                           ▼                                     │
│                  /var/log/oscap/                                │
│                  ├── cis-results-YYYY-MM-DD.xml                 │
│                  ├── cis-report-YYYY-MM-DD.html                 │
│                  ├── nist-results-YYYY-MM-DD.xml                │
│                  └── nist-report-YYYY-MM-DD.html                │
└─────────────────────────────────────────────────────────────────┘
```

## 2. Konfiguracja w projekcie

### Zmienne Ansible (inventory/group_vars/all.yml)

```yaml
compliance:
  openscap:
    profile_cis: "xccdf_org.ssgproject.content_profile_cis"
    profile_nist: "xccdf_org.ssgproject.content_profile_ospp"
    profile_stig: "xccdf_org.ssgproject.content_profile_stig"
    datastream: "/usr/share/xml/scap/ssg/content/ssg-rhel9-ds.xml"
    results_dir: "/var/log/oscap"
    
  targets:
    cis_score: 90      # Cel: 90% zgodności z CIS
    nist_score: 85     # Cel: 85% zgodności z NIST
```

### Dostępne profile dla RHEL 9 / AlmaLinux 9

| Profil | ID | Opis | Użycie |
|--------|-----|------|--------|
| CIS Level 1 | `xccdf_org.ssgproject.content_profile_cis` | Podstawowy hardening | **Domyślny w projekcie** |
| CIS Server L1 | `xccdf_org.ssgproject.content_profile_cis_server_l1` | Serwery produkcyjne | Bardziej restrykcyjny |
| NIST SP 800-53 | `xccdf_org.ssgproject.content_profile_ospp` | Zgodność z NIST | **Używany w projekcie** |
| DISA STIG | `xccdf_org.ssgproject.content_profile_stig` | Środowiska rządowe | Bardzo restrykcyjny |
| PCI-DSS | `xccdf_org.ssgproject.content_profile_pci-dss` | Karty płatnicze | Specjalistyczny |

## 3. Podstawowe komendy

### Lista dostępnych profili
```bash
oscap info /usr/share/xml/scap/ssg/content/ssg-rhel9-ds.xml
```

### Skan CIS Benchmark
```bash
sudo oscap xccdf eval \
  --profile xccdf_org.ssgproject.content_profile_cis \
  --results /var/log/oscap/cis-results.xml \
  --report /var/log/oscap/cis-report.html \
  /usr/share/xml/scap/ssg/content/ssg-rhel9-ds.xml
```

### Skan NIST SP 800-53
```bash
sudo oscap xccdf eval \
  --profile xccdf_org.ssgproject.content_profile_ospp \
  --results /var/log/oscap/nist-results.xml \
  --report /var/log/oscap/nist-report.html \
  /usr/share/xml/scap/ssg/content/ssg-rhel9-ds.xml
```

## 4. Interpretacja wyników

### Exit codes
- `0` - Wszystkie reguły passed
- `1` - Błąd podczas ewaluacji
- `2` - Niektóre reguły failed (normalny wynik)

### Statusy reguł
- **pass** - Reguła spełniona
- **fail** - Reguła niespełniona
- **notapplicable** - Reguła nie dotyczy tego systemu
- **notchecked** - Reguła nie mogła być sprawdzona
- **error** - Błąd podczas sprawdzania

## 5. Generowanie remediacji

### Ansible remediation
```bash
oscap xccdf generate fix \
  --profile xccdf_org.ssgproject.content_profile_cis \
  --fix-type ansible \
  /usr/share/xml/scap/ssg/content/ssg-rhel9-ds.xml > cis-remediation.yml
```

### Bash remediation
```bash
oscap xccdf generate fix \
  --profile xccdf_org.ssgproject.content_profile_cis \
  --fix-type bash \
  /usr/share/xml/scap/ssg/content/ssg-rhel9-ds.xml > cis-remediation.sh
```

## 6. Automatyzacja z Ansible

### Uruchomienie skanu
```bash
cd project-05-security-hardening/ansible
ansible-playbook playbooks/21-openscap-scan.yml
```

### Pobranie raportów
```bash
# Skopiuj raporty na control node
ansible all -m fetch -a "src=/var/log/oscap/cis-report-$(date +%Y-%m-%d).html dest=./reports/ flat=yes"
```

## 7. Best Practices

1. **Baseline scan** - Wykonaj skan przed hardening
2. **Dokumentuj wyjątki** - Nie wszystkie reguły są stosowalne
3. **Iteracyjne podejście** - Naprawiaj po kilka reguł na raz
4. **Testuj w lab** - Przed produkcją
5. **Regularne skany** - Cotygodniowo lub po zmianach
