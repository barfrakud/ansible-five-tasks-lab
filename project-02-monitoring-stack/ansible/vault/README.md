# Ansible Vault - Secrets Management

## Zawartość

Ten katalog zawiera zaszyfrowane sekrety używane przez playbooki Ansible.

## Pliki

| Plik | Opis |
|------|------|
| `secrets.yml.example` | Przykładowy plik z sekretami (niezaszyfrowany) |
| `secrets.yml` | Zaszyfrowany plik z prawdziwymi sekretami (nie w repo) |

## Instrukcja użycia

### 1. Utwórz plik z hasłem do vault

```bash
echo "TwojeSecureHaslo123!" > ~/.vault_pass
chmod 600 ~/.vault_pass
```

### 2. Skopiuj przykładowy plik

```bash
cp vault/secrets.yml.example vault/secrets.yml
```

### 3. Edytuj i ustaw prawdziwe wartości

```bash
vim vault/secrets.yml
```

### 4. Zaszyfruj plik

```bash
ansible-vault encrypt vault/secrets.yml
```

### 5. Edycja zaszyfrowanego pliku

```bash
ansible-vault edit vault/secrets.yml
```

### 6. Podgląd zawartości

```bash
ansible-vault view vault/secrets.yml
```

## Zmienne w secrets.yml

| Zmienna | Opis |
|---------|------|
| `vault_grafana_admin_password` | Hasło administratora Grafana |
| `vault_alertmanager_smtp_*` | Konfiguracja SMTP dla alertów email |
| `vault_alertmanager_slack_*` | Konfiguracja Slack webhook |

## Bezpieczeństwo

- **NIGDY** nie commituj niezaszyfrowanego pliku `secrets.yml`
- Plik `secrets.yml` jest w `.gitignore`
- Hasło do vault (`~/.vault_pass`) powinno być bezpieczne
