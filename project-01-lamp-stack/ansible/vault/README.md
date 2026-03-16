# Ansible Vault - Secrets Management

## Overview

This directory contains sensitive credentials encrypted with Ansible Vault.

## Files

- `secrets.yml` - Contains database passwords and other sensitive data

## Usage

### Initial Setup

1. Create a vault password file:
```bash
echo "your-secure-vault-password" > ~/.vault_pass
chmod 600 ~/.vault_pass
```

2. Encrypt the secrets file:
```bash
ansible-vault encrypt vault/secrets.yml --vault-password-file ~/.vault_pass
```

### Editing Secrets

```bash
ansible-vault edit vault/secrets.yml --vault-password-file ~/.vault_pass
```

### Viewing Secrets

```bash
ansible-vault view vault/secrets.yml --vault-password-file ~/.vault_pass
```

### Running Playbooks

```bash
ansible-playbook playbooks/site.yml --vault-password-file ~/.vault_pass
```

## Security Best Practices

1. **Never commit unencrypted secrets** to version control
2. **Use strong vault passwords** (at least 20 characters)
3. **Store vault password securely** - consider using a password manager
4. **Rotate passwords regularly** - update secrets and re-encrypt
5. **Limit access** to vault password file (chmod 600)

## Variables Stored

| Variable | Description |
|----------|-------------|
| `vault_mariadb_root_password` | MariaDB root user password |
| `vault_db_passwords.blog_user` | Blog database user password |
| `vault_db_passwords.shop_user` | Shop database user password |

## Example secrets.yml Content

```yaml
# MariaDB root password
vault_mariadb_root_password: "secure_root_password_here"

# Database user passwords (for 3 websites)
vault_db_passwords:
  blog_user: "blog_secure_password"
  shop_user: "shop_secure_password"
```
