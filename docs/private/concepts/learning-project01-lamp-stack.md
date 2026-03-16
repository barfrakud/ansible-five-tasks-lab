# Learning Guide: Projekt 01 — LAMP Stack

## 1. Co robimy i dlaczego

Firma potrzebuje szybko wdrożyć trzy aplikacje webowe: stronę korporacyjną, blog i sklep internetowy. Zamiast ręcznie instalować Apache, PHP i MariaDB na dwóch serwerach, automatyzujemy wszystko Ansible — od instalacji pakietów, przez konfigurację VirtualHostów, po tworzenie baz danych z użytkownikami.

---

## 2. Kluczowe koncepty

### Separacja warstw (Web ↔ DB)
**Analogia:** W restauracji kuchnia (baza danych) jest oddzielona od sali (web server). Kelner (PHP) przynosi zamówienie z sali do kuchni i wraca z daniem. Jeśli kuchnia się zepsuje, sala nadal stoi. Jeśli sala jest pełna, kuchnia pracuje normalnie.

W projekcie:
- **node1** (Web) — Apache + PHP-FPM. Serwuje HTML, wykonuje PHP, łączy się z bazą po sieci
- **node2** (DB) — MariaDB. Przechowuje dane, akceptuje połączenia TYLKO z node1

Dlaczego separacja?
- **Bezpieczeństwo** — baza nie jest wystawiona na internet
- **Skalowalność** — możesz dodać drugi web server bez zmiany bazy
- **Backup** — backupujesz bazę niezależnie od plików

### Apache VirtualHosts
**Analogia:** Jeden serwer fizyczny to jak blok mieszkalny. Każde mieszkanie (VirtualHost) ma swój adres (domenę) i wnętrze (katalog /var/www/site). Listonosz (DNS) patrzy na adres i dostarcza paczkę do właściwego mieszkania.

Jak to działa:
1. Przeglądarka wysyła HTTP request z nagłówkiem `Host: blog.lab.local`
2. Apache sprawdza `ServerName` we wszystkich VirtualHostach
3. Znajduje match → serwuje pliki z odpowiedniego `DocumentRoot`

```apache
<VirtualHost *:80>
    ServerName blog.lab.local
    DocumentRoot /var/www/blog/public_html
</VirtualHost>
```

Trzy strony na jednym serwerze, jeden IP:
- `company.lab.local` → `/var/www/company/public_html`
- `blog.lab.local` → `/var/www/blog/public_html`
- `shop.lab.local` → `/var/www/shop/public_html`

### PHP-FPM (FastCGI Process Manager)
**Analogia:** Wyobraź sobie, że Apache to recepcjonista, a PHP-FPM to zespół programistów w back-office. Recepcjonista (Apache) przyjmuje żądanie klienta i przekazuje je programiście (PHP-FPM worker) przez okienko (socket). Programista przetwarza żądanie i oddaje wynik.

Dlaczego FPM a nie mod_php?
- **Wydajność** — pula workerów, recykling procesów
- **Izolacja** — osobne poole per strona (różni użytkownicy)
- **Bezpieczeństwo** — PHP nie działa jako moduł Apache (mniej uprawnień)

Komunikacja Apache ↔ PHP-FPM przez Unix socket (`/run/php-fpm/www.sock`) — szybsze niż TCP.

### MariaDB — bezpieczna konfiguracja
**Analogia:** Baza danych to sejf w banku. Domyślnie drzwi są otwarte (test databases, anonymous users, remote root). Hardening to zamknięcie drzwi, zmiana zamków i wydanie kluczy tylko uprawnionym.

Kluczowe kroki:
- `bind-address = 0.0.0.0` — akceptuj połączenia zdalne (ale firewall ogranicza do node1)
- Usunięcie anonymous users i test databases
- Dedykowane konta per baza: `blog_user@10.28.0.201` → `blog_db`, `shop_user@10.28.0.201` → `shop_db`
- Firewall: port 3306 TYLKO z IP node1 (10.28.0.201)

### SELinux w kontekście LAMP
**Analogia:** SELinux to strażnik, który sprawdza nie KTO chce wejść (to robi firewall), ale CZY TA OPERACJA JEST DOZWOLONA w kontekście danego programu. Apache może czytać pliki z `/var/www`, ale nie z `/home`. Nawet jeśli uprawnienia Linuxowe pozwalają.

Kluczowe ustawienia:
- `httpd_can_network_connect_db = on` — Apache (PHP) może łączyć się z bazą po sieci
- Konteksty plików: `/var/www` musi mieć kontekst `httpd_sys_content_t`
- Jeśli SELinux blokuje: `ausearch -m avc -ts recent` pokaże co zostało zablokowane

### Ansible Roles — modularność
**Analogia:** Role to jak specjaliści w firmie budowlanej. Hydraulik (rola `mariadb`) zajmuje się rurami, elektryk (rola `apache`) oświetleniem, malarz (rola `php`) wnętrzem. Każdy wie co robi, ma swoje narzędzia (tasks, templates, handlers, defaults).

Struktura roli:
```
roles/apache/
├── tasks/main.yml       # Co robić
├── handlers/main.yml    # Jak reagować na zmiany (restart httpd)
├── templates/vhost.j2   # Szablony konfiguracji
├── defaults/main.yml    # Domyślne wartości zmiennych
└── files/               # Statyczne pliki
```

### Ansible Vault
**Analogia:** Vault to sejf na hasła. Plik `secrets.yml` zawiera hasła do baz danych. Ansible-vault szyfruje go AES-256. Hasło do sejfu jest w pliku `~/.vault_pass` (który NIGDY nie trafia do Git).

```bash
ansible-vault encrypt vault/secrets.yml    # szyfruj
ansible-vault edit vault/secrets.yml       # edytuj (odszyfruje → edycja → zaszyfruje)
ansible-vault view vault/secrets.yml       # podgląd
```

### Handlers — reagowanie na zmiany
**Analogia:** Handler to jak alarm pożarowy. Nie działa cały czas — reaguje tylko gdy coś się zmieni. Jeśli zmienisz konfigurację Apache (template), handler zrobi `systemctl restart httpd`. Jeśli nic się nie zmieni — handler się nie uruchomi.

```yaml
# W task:
- name: Deploy Apache config
  template:
    src: httpd.conf.j2
    dest: /etc/httpd/conf/httpd.conf
  notify: Restart Apache    # ← „pociągnij za alarm"

# W handler:
- name: Restart Apache      # ← alarm reaguje
  systemd:
    name: httpd
    state: restarted
```

---

## 3. Co się dzieje krok po kroku

Po uruchomieniu `ansible-playbook playbooks/site.yml`:

1. **Rola `common`** na node1 i node2:
   - Instalacja pakietów bazowych
   - Konfiguracja timezone, SELinux enforcing

2. **Rola `mariadb`** na node2:
   - Instalacja MariaDB → start → enable
   - Zmiana bind-address na 0.0.0.0
   - Tworzenie baz: blog_db, shop_db
   - Tworzenie użytkowników: blog_user, shop_user (dostęp z 10.28.0.201)
   - Firewall: port 3306 → rich rule (tylko z node1)

3. **Rola `apache`** na node1:
   - Instalacja Apache → start → enable
   - 3 VirtualHosty z szablonów Jinja2
   - Katalogi /var/www/{company,blog,shop}
   - SELinux: httpd_can_network_connect_db = on
   - Firewall: port 80, 443

4. **Rola `php`** na node1:
   - Instalacja PHP + moduły
   - Konfiguracja php.ini, PHP-FPM
   - Strony testowe (index.php, info.php, db-test.php)

---

## 4. Oczekiwany wynik

- `curl -H "Host: company.lab.local" http://10.28.0.201/` → strona firmowa
- `curl -H "Host: blog.lab.local" http://10.28.0.201/db-test.php` → „Connected to blog_db"
- `curl -H "Host: shop.lab.local" http://10.28.0.201/db-test.php` → „Connected to shop_db"
- `getenforce` na obu nodach → Enforcing
- `firewall-cmd --list-all` na node2 → port 3306 tylko z 10.28.0.201
- Drugie uruchomienie playbooka → `changed=0`

---

## 5. Dlaczego to ważne w produkcji

- **LAMP to fundament** — większość stron internetowych na świecie działa na wariacjach tego stosu
- **VirtualHosts** — hosting wielu stron na jednym serwerze (shared hosting, wewnętrzne aplikacje)
- **Separacja warstw** — standard w architekturze (web tier, app tier, db tier)
- **SELinux** — wymagany w środowiskach regulowanych (PCI-DSS, HIPAA). Wyłączenie = red flag w audycie
- **Vault** — nigdy plaintext haseł w repozytorium. To basics bezpieczeństwa

---

## 6. Co musisz umieć wytłumaczyć

1. Jak działa Apache VirtualHost? (ServerName, DocumentRoot, nagłówek Host)
2. Czym jest PHP-FPM i dlaczego jest lepszy od mod_php? (izolacja, wydajność, socket vs TCP)
3. Jak zabezpieczyłeś MariaDB? (bind-address, firewall, dedykowane konta, usunięcie test DB)
4. Co to jest SELinux i jakie booleans ustawiłeś? (httpd_can_network_connect_db)
5. Jak działa Ansible Vault? (szyfrowanie AES-256, vault_password_file)
6. Co to jest handler i kiedy się uruchamia? (notify → handler, tylko przy changed)
7. Czym jest rola w Ansible? (modularność, reużywalność, struktura katalogów)
8. Jak testujesz idempotentność playbooka? (drugie uruchomienie → changed=0)

---

## 7. Najczęstsze błędy

1. **SELinux blokuje PHP → MariaDB** — zapomnienie o `httpd_can_network_connect_db`. Diagnoza: `ausearch -m avc`
2. **MariaDB bind-address = 127.0.0.1** — domyślne ustawienie. Node1 nie może się połączyć. Zmień na 0.0.0.0
3. **PHP-FPM socket permissions** — Apache musi mieć dostęp do `/run/php-fpm/www.sock`. Sprawdź `listen.owner` w www.conf
4. **Kolejność wdrożenia** — DB przed Web! Web serwer potrzebuje działającej bazy (db-test.php)
5. **Firewall blokuje port 80** — `firewall-cmd --add-service=http --permanent && firewall-cmd --reload`
6. **Vault niezaszyfrowany w Git** — NIGDY nie commituj plaintext `secrets.yml`. Dodaj do `.gitignore` lub zaszyfruj
7. **Brak DNS/hosts** — w przeglądarce musisz dodać wpisy do `/etc/hosts` (Windows: `C:\Windows\System32\drivers\etc\hosts`)
