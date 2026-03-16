# Ansible Vault - Bezpieczne przechowywanie haseł

## Konfiguracja

### Krok 1: Utwórz plik z hasłem do vault

```bash
echo "TwojeSecureHaslo123!" > ~/.vault_pass
chmod 600 ~/.vault_pass
```

### Krok 2: Skopiuj i zaszyfruj secrets

```bash
cd vault/
cp secrets.yml.example secrets.yml
ansible-vault encrypt secrets.yml
```

### Krok 3: Edycja zaszyfrowanego pliku

```bash
ansible-vault edit secrets.yml
```

## Zmienne w secrets.yml

| Zmienna | Opis |
|---------|------|
| `vault_db_backup_password` | Hasło użytkownika backup w MariaDB |
| `vault_mariadb_root_password` | Hasło root MariaDB |

## Bezpieczeństwo

- **NIGDY** nie commituj niezaszyfrowanego `secrets.yml`
- Plik `~/.vault_pass` powinien mieć uprawnienia `600`
- W produkcji używaj zewnętrznego systemu zarządzania sekretami (HashiCorp Vault, AWS Secrets Manager)
