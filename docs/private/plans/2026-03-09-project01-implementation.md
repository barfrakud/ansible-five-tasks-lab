# Plan implementacji: Projekt 01 — LAMP Stack

**Data:** 2026-03-09
**Status:** Zrealizowany

---

## Co chcę osiągnąć

Zautomatyzować wdrożenie kompletnego stosu LAMP (Linux, Apache, MariaDB, PHP) na dwóch serwerach — web server (node1) z 3 stronami WWW (VirtualHosts) i database server (node2) z 2 bazami danych.

## Po co to robię

- Nauka Ansible roles, templates, handlers, vault
- Typowe zadanie sysadmina — wdrożenie środowiska webowego
- Demonstracja rozdzielenia warstw (web ↔ DB)
- Portfolio — fundamentalne umiejętności Linux admin

## Stan obecny

Infrastruktura z projektu 00 jest gotowa (control + node1 + node2).

## Kroki implementacji

1. **Rola `common`** — wspólna konfiguracja (pakiety, timezone, SELinux)

2. **Rola `apache`:**
   - Instalacja Apache + konfiguracja
   - 3 VirtualHosty: company.lab.local, blog.lab.local, shop.lab.local
   - Szablony Jinja2 dla vhostów
   - Firewall: port 80/443

3. **Rola `php`:**
   - PHP + moduły (mysqlnd, gd, mbstring, xml)
   - PHP-FPM z socket
   - Konfiguracja php.ini z szablonu

4. **Rola `mariadb`:**
   - Instalacja MariaDB + zabezpieczenie
   - 2 bazy danych: blog_db, shop_db
   - Użytkownicy DB z ograniczonymi uprawnieniami
   - bind-address: 0.0.0.0 (dostęp z node1)
   - Firewall: port 3306 tylko z node1

5. **SELinux:**
   - `httpd_can_network_connect_db = on` (Apache → MariaDB)
   - Konteksty dla /var/www

6. **Vault:**
   - Hasła DB w zaszyfrowanym pliku
   - Hasło Grafana admin

7. **Strony testowe:**
   - company: statyczna + info.php
   - blog: db-test.php (test połączenia z blog_db)
   - shop: db-test.php (test połączenia z shop_db)

## Ryzyka

- SELinux blokujący połączenie Apache → MariaDB (httpd_can_network_connect_db)
- PHP-FPM socket vs TCP — niezgodność konfiguracji
- MariaDB bind-address — domyślnie localhost, trzeba zmienić na 0.0.0.0

## Kryteria zakończenia

- 3 strony WWW dostępne z przeglądarki
- db-test.php na blog i shop łączy się z bazą
- SELinux enforcing, firewalld aktywny
- Playbook idempotentny (changed=0 przy ponownym uruchomieniu)
