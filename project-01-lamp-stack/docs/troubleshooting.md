# LAMP Stack - Troubleshooting Guide

## Common Issues and Solutions

---

## 1. Ansible Connection Issues

### Problem: SSH Connection Refused

```
node1 | UNREACHABLE! => {
    "msg": "Failed to connect to the host via ssh"
}
```

**Solutions:**

```bash
# 1. Verify VM is running
vagrant status

# 2. Test SSH manually
ssh ansible@192.168.56.11

# 3. Check SSH key
ssh-copy-id ansible@192.168.56.11

# 4. Verify inventory
cat inventory/hosts.yml
```

### Problem: Permission Denied

```
node1 | FAILED! => {
    "msg": "Missing sudo password"
}
```

**Solution:**
```bash
# Verify ansible user has passwordless sudo
ssh ansible@192.168.56.11 "sudo whoami"
# Should return: root
```

---

## 2. Apache Issues

### Problem: Apache Won't Start

```bash
# Check status
sudo systemctl status httpd

# Check logs
sudo journalctl -u httpd -n 50
sudo tail -f /var/log/httpd/error_log

# Test configuration
sudo httpd -t
```

**Common causes:**
- Port 80 already in use
- Syntax error in configuration
- Missing modules

### Problem: 403 Forbidden

```bash
# Check permissions
ls -la /var/www/html/
sudo chown -R apache:apache /var/www/html/

# Check SELinux context
ls -laZ /var/www/html/
sudo restorecon -Rv /var/www/html/
```

### Problem: PHP Files Download Instead of Execute

```bash
# Verify PHP-FPM is running
sudo systemctl status php-fpm

# Check Apache PHP configuration
cat /etc/httpd/conf.d/php.conf

# Restart services
sudo systemctl restart php-fpm httpd
```

---

## 3. PHP Issues

### Problem: PHP-FPM Socket Not Found

```
connect() to unix:/run/php-fpm/www.sock failed
```

**Solution:**
```bash
# Check PHP-FPM status
sudo systemctl status php-fpm

# Verify socket exists
ls -la /run/php-fpm/

# Check PHP-FPM configuration
sudo cat /etc/php-fpm.d/www.conf | grep listen

# Restart PHP-FPM
sudo systemctl restart php-fpm
```

### Problem: PHP Extensions Missing

```bash
# List installed modules
php -m

# Install missing module
sudo dnf install php-<module-name>

# Restart PHP-FPM
sudo systemctl restart php-fpm
```

---

## 4. MariaDB Issues

### Problem: Can't Connect to MariaDB

```
ERROR 2002 (HY000): Can't connect to local MySQL server through socket
```

**Solution:**
```bash
# Check MariaDB status
sudo systemctl status mariadb

# Start if not running
sudo systemctl start mariadb

# Check socket location
ls -la /var/lib/mysql/mysql.sock
```

### Problem: Access Denied for User

```
ERROR 1045 (28000): Access denied for user 'app_user'@'192.168.56.11'
```

**Solutions:**
```bash
# 1. Verify user exists
sudo mysql -u root -p
SELECT user, host FROM mysql.user;

# 2. Check privileges
SHOW GRANTS FOR 'app_user'@'192.168.56.%';

# 3. Reset password
ALTER USER 'app_user'@'192.168.56.%' IDENTIFIED BY 'NewPassword';
FLUSH PRIVILEGES;
```

### Problem: Remote Connection Refused

```bash
# 1. Check bind-address
sudo grep bind-address /etc/my.cnf.d/mariadb-server.cnf
# Should be: bind-address = 0.0.0.0

# 2. Check firewall
sudo firewall-cmd --list-all
# Should show port 3306 open for web server IP

# 3. Test local connection first
mysql -u app_user -p webapp_db

# 4. Test from web server
mysql -h 192.168.56.12 -u app_user -p webapp_db
```

---

## 5. SELinux Issues

### Problem: SELinux Blocking Apache

```bash
# Check for AVC denials
sudo ausearch -m avc -ts recent

# Check current booleans
getsebool -a | grep httpd

# Enable required booleans
sudo setsebool -P httpd_can_network_connect_db 1
sudo setsebool -P httpd_can_network_connect 1
```

### Problem: SELinux Context Wrong

```bash
# Check context
ls -laZ /var/www/html/

# Fix context
sudo semanage fcontext -a -t httpd_sys_content_t "/var/www/webapp(/.*)?"
sudo restorecon -Rv /var/www/webapp/
```

### Temporarily Disable SELinux (for testing only!)

```bash
# Set to permissive (logs but doesn't block)
sudo setenforce 0

# Check mode
getenforce

# Re-enable
sudo setenforce 1
```

---

## 6. Firewall Issues

### Problem: Port Not Accessible

```bash
# Check firewall status
sudo firewall-cmd --state

# List all rules
sudo firewall-cmd --list-all

# Add missing service/port
sudo firewall-cmd --permanent --add-service=http
sudo firewall-cmd --permanent --add-service=https
sudo firewall-cmd --reload
```

### Problem: MariaDB Port Blocked

```bash
# Add rich rule for specific IP
sudo firewall-cmd --permanent --add-rich-rule='rule family=ipv4 source address=192.168.56.11 port port=3306 protocol=tcp accept'
sudo firewall-cmd --reload
```

---

## 7. Ansible Vault Issues

### Problem: Vault Password Error

```
ERROR! Decryption failed
```

**Solutions:**
```bash
# 1. Verify password file exists
cat ~/.vault_pass

# 2. Re-encrypt with correct password
ansible-vault rekey vault/secrets.yml

# 3. Decrypt and re-encrypt
ansible-vault decrypt vault/secrets.yml
ansible-vault encrypt vault/secrets.yml
```

---

## 8. Debugging Commands

### Ansible Debugging

```bash
# Verbose output
ansible-playbook playbooks/site.yml -vvv

# Step by step
ansible-playbook playbooks/site.yml --step

# Start at specific task
ansible-playbook playbooks/site.yml --start-at-task="Task Name"

# Check syntax
ansible-playbook playbooks/site.yml --syntax-check

# List tasks
ansible-playbook playbooks/site.yml --list-tasks
```

### System Debugging

```bash
# Check all services
sudo systemctl list-units --type=service --state=running

# Check listening ports
sudo ss -tlnp

# Check logs
sudo journalctl -xe
sudo tail -f /var/log/messages
```

---

## 9. Quick Fixes Checklist

- [ ] VMs are running (`vagrant status`)
- [ ] SSH keys are configured
- [ ] Ansible collections installed
- [ ] Vault password file exists and has correct permissions
- [ ] Services are running (httpd, php-fpm, mariadb)
- [ ] Firewall rules are correct
- [ ] SELinux booleans are set
- [ ] File permissions are correct
- [ ] Database user has correct privileges
