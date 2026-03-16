## 1. O co chodzi w Vagrant – model mentalny

- **[Problem]**: chcesz mieć powtarzalne środowisko labowe (kilka VM), a nie klikać wszystkiego ręcznie w VirtualBox.
- **[Rozwiązanie]**: Vagrant czyta konfigurację z [Vagrantfile](cci:7://file:///c:/Users/Bartek/OneDrive/04_IT/Linux%20System%20Administrator%20RHEL%20&%20Ansible%20Projects/five-projects-rhel-sysadmin-ansible/project-00-infrastructure/vagrant/Vagrantfile:0:0-0:0), na jej podstawie:
  - tworzy i uruchamia maszyny wirtualne u wybranego **providera** (u Ciebie: VirtualBox),
  - konfiguruje je (**provisioning**) – skrypty, Ansible itp.,
  - pozwala łatwo nimi sterować (`up`, `halt`, `reload`, `destroy`).

**Najważniejsza idea**:  
Vagrant traktuj jak **„kompilator” Twojej infrastruktury**:

- Ty opisujesz środowisko w kodzie ([Vagrantfile](cci:7://file:///c:/Users/Bartek/OneDrive/04_IT/Linux%20System%20Administrator%20RHEL%20&%20Ansible%20Projects/five-projects-rhel-sysadmin-ansible/project-00-infrastructure/vagrant/Vagrantfile:0:0-0:0) + [config.yaml](cci:7://file:///c:/Users/Bartek/OneDrive/04_IT/Linux%20System%20Administrator%20RHEL%20&%20Ansible%20Projects/five-projects-rhel-sysadmin-ansible/project-00-infrastructure/vagrant/config.yaml:0:0-0:0)).
- On z tego **za każdym razem** odtwarza identyczne VM.

---

## 2. Co się dzieje, gdy w tym projekcie zrobisz `vagrant up`

Zakładam, że jesteś w katalogu:

```bash
cd project-00-infrastructure/vagrant
vagrant up
```

### Krok 1: Vagrant szuka i ładuje [Vagrantfile](cci:7://file:///c:/Users/Bartek/OneDrive/04_IT/Linux%20System%20Administrator%20RHEL%20&%20Ansible%20Projects/five-projects-rhel-sysadmin-ansible/project-00-infrastructure/vagrant/Vagrantfile:0:0-0:0)

- Vagrant zaczyna od znalezienia [Vagrantfile](cci:7://file:///c:/Users/Bartek/OneDrive/04_IT/Linux%20System%20Administrator%20RHEL%20&%20Ansible%20Projects/five-projects-rhel-sysadmin-ansible/project-00-infrastructure/vagrant/Vagrantfile:0:0-0:0) (w bieżącym katalogu).
- Uruchamia go jako **skrypt Ruby**.

U Ciebie na początku:

```ruby
require 'yaml'
config_file = File.join(File.dirname(__FILE__), 'config.yaml')
settings = YAML.load_file(config_file)
profile = ENV['VAGRANT_PROFILE'] || 'standard'
profile_settings = settings['profiles'][profile] if ...
```

Co to znaczy:

- Wczytuje plik [config.yaml](cci:7://file:///c:/Users/Bartek/OneDrive/04_IT/Linux%20System%20Administrator%20RHEL%20&%20Ansible%20Projects/five-projects-rhel-sysadmin-ansible/project-00-infrastructure/vagrant/config.yaml:0:0-0:0) (tam jest lista maszyn, domena, sieć, profile zasobów).
- Sprawdza zmienną środowiskową `VAGRANT_PROFILE` (np. `minimal`, `standard`, `full`).
  - Brak zmiennej → używa profilu `standard`.

### Krok 2: Ustawienia globalne środowiska

W bloku:

```ruby
Vagrant.configure("2") do |config|
  config.vm.box = settings['settings']['box']              # "almalinux/9"
  config.vm.box_version = settings['settings']['box_version'] # "9.7.20251119"
  config.vm.box_architecture = "amd64"
  config.vm.box_check_update = false

  config.vm.synced_folder ".", "/vagrant", disabled: true
  config.vm.boot_timeout = 600
  ...
end
```

Vagrant:

- **Box**: bazowy obraz systemu → `almalinux/9` (kompatybilny z RHEL 9).
- **Version**: przypięta do `9.7.20251119` dla powtarzalności środowiska.
- **Synced folder**: domyślnie [/vagrant](cci:7://file:///c:/Users/Bartek/OneDrive/04_IT/Linux%20System%20Administrator%20RHEL%20&%20Ansible%20Projects/five-projects-rhel-sysadmin-ansible/project-00-infrastructure/vagrant:0:0-0:0) byłoby mapą na katalog projektu; Ty to wyłączasz (`disabled: true`).
- **boot_timeout 600** – czeka do 10 minut na start VM.

Te ustawienia dotyczą **wszystkich maszyn**.

### Krok 3: Iteracja po maszynach z [config.yaml](cci:7://file:///c:/Users/Bartek/OneDrive/04_IT/Linux%20System%20Administrator%20RHEL%20&%20Ansible%20Projects/five-projects-rhel-sysadmin-ansible/project-00-infrastructure/vagrant/config.yaml:0:0-0:0)

W [config.yaml](cci:7://file:///c:/Users/Bartek/OneDrive/04_IT/Linux%20System%20Administrator%20RHEL%20&%20Ansible%20Projects/five-projects-rhel-sysadmin-ansible/project-00-infrastructure/vagrant/config.yaml:0:0-0:0):

```yaml
machines:
  - name: control
    ip: "10.28.0.200"
    role: control
  - name: node1
    ip: "10.28.0.201"
    role: managed
  - name: node2
    ip: "10.28.0.202"
    role: managed
  - name: node3
    ip: "10.28.0.203"
    role: managed
  - name: node4
    ip: "10.28.0.204"
    role: managed
    enabled: false    # Włącz przed project-03 (Backup)
  - name: node5
    ip: "10.28.0.205"
    role: managed
    enabled: false    # Włącz przed project-05 (Security)
```

W [Vagrantfile](cci:7://file:///c:/Users/Bartek/OneDrive/04_IT/Linux%20System%20Administrator%20RHEL%20&%20Ansible%20Projects/five-projects-rhel-sysadmin-ansible/project-00-infrastructure/vagrant/Vagrantfile:0:0-0:0):

```ruby
settings['machines'].each do |machine|
  next if machine['enabled'] == false

  config.vm.define machine['name'] do |node|
    ...
  end
end
```

Co się dzieje:

- Dla każdego wpisu z `machines` Vagrant **tworzy definicję VM**:
  - `control`
  - `node1`
  - `node2`
  - `node3` jest pomijany, bo ma `enabled: false`.
- `config.vm.define "control"` oznacza: „będzie VM o nazwie logicznej `control`”.

### Krok 4: Konfiguracja pojedynczej VM

Dla każdej VM:

```ruby
node.vm.hostname = "#{machine['hostname']}.#{settings['settings']['domain']}" 
# np. control.lab.local

node.vm.network "private_network",
  ip: machine['ip'],
  netmask: settings['settings']['network']['netmask']
```

- **hostname**: `control.lab.local`, `node1.lab.local`, …
- **network**: `private_network` – sieć host-only 192.168.56.0/24:
  - dostępne z hosta (Twojego Windowsa),
  - niedostępne z internetu/LAN (izolowane lab).

### Krok 5: Provider VirtualBox – tworzenie VM w hypervisorze

```ruby
node.vm.provider "virtualbox" do |vb|
  vb.name = "Lab-#{machine['name']}"
  memory = profile_settings ? profile_settings['memory'] : machine['memory']
  cpus   = profile_settings ? profile_settings['cpus']   : machine['cpus']
  vb.memory = memory
  vb.cpus   = cpus
  vb.linked_clone = true
  vb.gui = false
  ...
end
```

Co robi Vagrant:

- **Provider**: mówi „hej VirtualBox, stwórz mi maszynę”:
  - nazwa w VB: `Lab-control`, `Lab-node1`, …
  - RAM/CPU:
    - jeśli ustawisz `VAGRANT_PROFILE=minimal` → bierze z `profiles.minimal` (`1536 MB`, `1 CPU`),
    - inaczej używa `memory`/`cpus` z [config.yaml](cci:7://file:///c:/Users/Bartek/OneDrive/04_IT/Linux%20System%20Administrator%20RHEL%20&%20Ansible%20Projects/five-projects-rhel-sysadmin-ansible/project-00-infrastructure/vagrant/config.yaml:0:0-0:0) przy każdej maszynie.
- `linked_clone = true` → szybkie klony, oszczędność miejsca.
- `gui = false` → VM startuje headless (bez okienka).

W tym momencie przy `vagrant up`:

1. Vagrant sprawdza, czy box `almalinux/9` jest pobrany, jeśli nie – ściąga z Vagrant Cloud.
2. Tworzy VM w VirtualBox.
3. Podpina sieć, ustawia RAM/CPU.
4. Uruchamia maszynę i czeka aż wystartuje.

### Krok 6: Provisioning – konfiguracja wewnątrz VM

Po starcie gołego AlmaLinuxa Vagrant wykonuje **provisionery**.

U Ciebie:

#### 6.1. Wspólny bootstrap dla wszystkich maszyn

```ruby
node.vm.provision "shell",
  path: "scripts/bootstrap-common.sh",
  args: [ machine['ip'], machine['hostname'], domain, ansible_user, ansible_pass ],
  name: "Common Bootstrap"
```

- Vagrant kopiuje [scripts/bootstrap-common.sh](cci:7://file:///c:/Users/Bartek/OneDrive/04_IT/Linux%20System%20Administrator%20RHEL%20&%20Ansible%20Projects/five-projects-rhel-sysadmin-ansible/project-00-infrastructure/vagrant/scripts/bootstrap-common.sh:0:0-0:0) do VM i uruchamia go z argumentami.
- Ten skrypt:
  - ustawia podstawowe rzeczy (pakiety, hostname, repozytoria, użytkownika [ansible](cci:7://file:///c:/Users/Bartek/OneDrive/04_IT/Linux%20System%20Administrator%20RHEL%20&%20Ansible%20Projects/five-projects-rhel-sysadmin-ansible/project-00-infrastructure/vagrant/ansible:0:0-0:0) itp. – szczegóły są w samym skrypcie).

#### 6.2. Specjalne kroki dla roli `control`

Dla maszyny z `role: control`:

```ruby
node.vm.provision "shell", path: "scripts/bootstrap-control.sh", ...
node.vm.provision "file", source: "files/ansible.cfg", destination: "/tmp/ansible.cfg"
node.vm.provision "file", source: "ansible/inventory.ini", destination: "/tmp/inventory.ini"

node.vm.provision "shell", inline: <<-SHELL
  # przeniesienie ansible.cfg, inventory.ini na miejsce
SHELL
```

To robi z `control` **Ansible Control Node**:

- instaluje Ansible,
- przenosi `ansible.cfg` do `/etc/ansible/ansible.cfg`,
- tworzy katalog `/home/ansible/ansible` z [inventory.ini](cci:7://file:///c:/Users/Bartek/OneDrive/04_IT/Linux%20System%20Administrator%20RHEL%20&%20Ansible%20Projects/five-projects-rhel-sysadmin-ansible/project-00-infrastructure/vagrant/ansible/inventory.ini:0:0-0:0),
- linkuje `/etc/ansible/hosts` → inventory.

Dla maszyn z `role: managed`:

```ruby
node.vm.provision "shell",
  path: "scripts/bootstrap-node.sh",
  args: [ansible_user]
```

- przygotowuje je jako zdalne hosty Ansible (firewalld/ssh/sudo, user [ansible](cci:7://file:///c:/Users/Bartek/OneDrive/04_IT/Linux%20System%20Administrator%20RHEL%20&%20Ansible%20Projects/five-projects-rhel-sysadmin-ansible/project-00-infrastructure/vagrant/ansible:0:0-0:0) itd.).

#### 6.3. Automatyczne `/etc/hosts` na wszystkich VM

```ruby
hosts_entries = settings['machines']
  .select { |m| m['enabled'] != false }
  .map { |m| "#{m['ip']} #{m['hostname']}.#{domain} #{m['hostname']}" }
  .join("\n")

node.vm.provision "shell", inline: <<-SHELL
  # usuń stare wpisy i dopisz "Lab hosts - generated by Vagrant"
SHELL
```

- Dla **każdej** maszyny generuje ten sam blok `/etc/hosts`:
  - możesz pingować `control`, `node1`, `node2` po nazwie.

### Krok 7: Dodatkowe provisionery tylko na `control` (po wszystkich maszynach)

Na końcu:

```ruby
control_machine = settings['machines'].find { |m| m['role'] == 'control' && m['enabled'] != false }

if control_machine
  config.vm.define control_machine['name'] do |control|
    control.vm.provision "shell", name: "Distribute SSH Keys", inline: ...
    control.vm.provision "shell", name: "Verify Ansible Connectivity", inline: ...
  end
end
```

To jest **drugie `define`** tej samej maszyny `control` – Vagrant **scala** konfiguracje.

Co się dzieje na końcu `vagrant up`:

1. Na `control` działa skrypt **„Distribute SSH Keys”**:
   - bierze klucz `/home/ansible/.ssh/id_ed25519.pub`,
   - dla wszystkich managed node’ów (node1, node2) robi `ssh-copy-id` z retry,
   - efekt: Ansible może łączyć się po SSH bez hasła.
2. Potem skrypt **„Verify Ansible Connectivity”**:
   - `cd ~/ansible`,
   - `ansible all -m ping` → testuje połączenie,
   - drukuje ładne podsumowanie IP i komend.

---

## 3. Najważniejsze pojęcia Vagrant – na Twoim przykładzie

- **Vagrantfile**  
  Plik główny konfiguracji. U Ciebie: [project-00-infrastructure/vagrant/Vagrantfile](cci:7://file:///c:/Users/Bartek/OneDrive/04_IT/Linux%20System%20Administrator%20RHEL%20&%20Ansible%20Projects/five-projects-rhel-sysadmin-ansible/project-00-infrastructure/vagrant/Vagrantfile:0:0-0:0).  
  Opisuje:
  - jakiego boxa użyć,
  - jakie maszyny stworzyć,
  - jak je skonfigurować (provider, sieć, provisioning).

- **Box**  
  Gotowy obraz systemu (jak template VM).  
  U Ciebie: `almalinux/9` w `settings.box`.

- **Provider**  
  Backend wirtualizacji.  
  U Ciebie: `"virtualbox"` (`settings.settings.provider`, plus blok `node.vm.provider "virtualbox"`).

- **Machine / `config.vm.define`**  
  Logiczna definicja VM: `control`, `node1`, `node2`…  
  W środku tej definicji ustawiasz hostname, IP, provisionery itd.

- **Provisioner**  
  Mechanizm konfigurowania VM po starcie:
  - `shell` – skrypty `bootstrap-*.sh` i inline bash,
  - `file` – kopiowanie `ansible.cfg`, [inventory.ini](cci:7://file:///c:/Users/Bartek/OneDrive/04_IT/Linux%20System%20Administrator%20RHEL%20&%20Ansible%20Projects/five-projects-rhel-sysadmin-ansible/project-00-infrastructure/vagrant/ansible/inventory.ini:0:0-0:0).
  Ansible w Twoim projekcie jest **drugim poziomem**: Vagrant installuje i przygotowuje Ansible, potem Ansible konfiguruje aplikacje/usługi.

- **Synced folder**  
  Domyślnie: katalog projektu ↔ [/vagrant](cci:7://file:///c:/Users/Bartek/OneDrive/04_IT/Linux%20System%20Administrator%20RHEL%20&%20Ansible%20Projects/five-projects-rhel-sysadmin-ansible/project-00-infrastructure/vagrant:0:0-0:0) w VM.  
  U Ciebie jest wyłączony (`disabled: true`), żeby VM były „czystsze”.

- **Network – `public_network` (bridged)**  
  Sieć bridge:
  - host → VM po IP 10.28.0.x,
  - VM między sobą,
  - dostęp z sieci lokalnej (LAN).

- **Profile (`profiles` + `VAGRANT_PROFILE`)**  
  To nie jest natywna funkcja Vagrant, tylko wzorzec w Twoim projekcie:
  - w [config.yaml](cci:7://file:///c:/Users/Bartek/OneDrive/04_IT/Linux%20System%20Administrator%20RHEL%20&%20Ansible%20Projects/five-projects-rhel-sysadmin-ansible/project-00-infrastructure/vagrant/config.yaml:0:0-0:0) masz `profiles: minimal/standard/full`,
  - wybierasz profile przez `VAGRANT_PROFILE=minimal vagrant up`,
  - steruje to RAM/CPU dla wszystkich VM naraz.

- **[.vagrant/](cci:7://file:///c:/Users/Bartek/OneDrive/04_IT/Linux%20System%20Administrator%20RHEL%20&%20Ansible%20Projects/five-projects-rhel-sysadmin-ansible/project-00-infrastructure/vagrant/.vagrant:0:0-0:0) katalog**  
  Tworzy go Vagrant w katalogu [vagrant/](cci:7://file:///c:/Users/Bartek/OneDrive/04_IT/Linux%20System%20Administrator%20RHEL%20&%20Ansible%20Projects/five-projects-rhel-sysadmin-ansible/project-00-infrastructure/vagrant:0:0-0:0):
  - zapisuje tam stan VM, informacje o boxach, mapowania do VirtualBox,
  - **nie edytuj ręcznie**.

- **Podstawowe komendy w tym projekcie**  
  - `vagrant up` – tworzy/uruchamia wszystkie aktywne maszyny i wykonuje provisioning.
  - `VAGRANT_PROFILE=minimal vagrant up` – to samo, ale z profilem minimalnym.
  - `vagrant status` – sprawdzasz, które VM działają.
  - `vagrant ssh control` – logujesz się na control node.
  - `vagrant halt` – wyłącza VM.
  - `vagrant destroy` – usuwa VM (zostaje tylko konfiguracja w repo).

---

## 4. Jak z tego się „nauczyć” Vagranta praktycznie

Proponowany eksperyment (w tym projekcie):

1. **Uruchom lab**:  
   `cd project-00-infrastructure/vagrant`  
   `VAGRANT_PROFILE=minimal vagrant up`
2. **Obserwuj output**:
   - Zwróć uwagę, kiedy Vagrant:
     - tworzy VM,
     - provisionuje (nazwy „Common Bootstrap”, „Control Node Setup”, „Managed Node Setup” itd. pochodzą z `name:` w provisionerach).
3. **Wejdź do `control`**:  
   `vagrant ssh control`  
   i zobacz `/etc/hosts`, `/etc/ansible/ansible.cfg`, `~/ansible/inventory.ini`.
4. **Zmień coś w [config.yaml](cci:7://file:///c:/Users/Bartek/OneDrive/04_IT/Linux%20System%20Administrator%20RHEL%20&%20Ansible%20Projects/five-projects-rhel-sysadmin-ansible/project-00-infrastructure/vagrant/config.yaml:0:0-0:0)** (np. `enabled` dla `node3`, RAM w profilu)  
   i zrób `vagrant reload --provision`, zobacz jak Twoje zmiany opisane w YAML-u przekładają się na realne VM.

---

### Podsumowanie

- Wyjaśniłem **ogólną zasadę działania Vagranta** oraz **pełny przebieg `vagrant up`** dla projektu [project-00-infrastructure](cci:7://file:///c:/Users/Bartek/OneDrive/04_IT/Linux%20System%20Administrator%20RHEL%20&%20Ansible%20Projects/five-projects-rhel-sysadmin-ansible/project-00-infrastructure:0:0-0:0).
- Pokazałem, jak [Vagrantfile](cci:7://file:///c:/Users/Bartek/OneDrive/04_IT/Linux%20System%20Administrator%20RHEL%20&%20Ansible%20Projects/five-projects-rhel-sysadmin-ansible/project-00-infrastructure/vagrant/Vagrantfile:0:0-0:0) + [config.yaml](cci:7://file:///c:/Users/Bartek/OneDrive/04_IT/Linux%20System%20Administrator%20RHEL%20&%20Ansible%20Projects/five-projects-rhel-sysadmin-ansible/project-00-infrastructure/vagrant/config.yaml:0:0-0:0) definiują:
  - boxa, provider, sieć, maszyny, provisioning,
  - automatyczne `/etc/hosts`, użytkownika Ansible, dystrybucję kluczy SSH.
- Zdefiniowałem najważniejsze pojęcia (box, provider, provisioner, profiles, private_network, synced_folder) na Twoim konkretnym przykładzie.

Jeśli chcesz, w kolejnym kroku mogę:
- przejść linijka po linijce przez [Vagrantfile](cci:7://file:///c:/Users/Bartek/OneDrive/04_IT/Linux%20System%20Administrator%20RHEL%20&%20Ansible%20Projects/five-projects-rhel-sysadmin-ansible/project-00-infrastructure/vagrant/Vagrantfile:0:0-0:0) i wytłumaczyć dokładnie każdy fragment,  
albo  
- pomóc Ci zaprojektować **własny prosty Vagrantfile od zera**, żebyś sam go „napisał z pamięci”.
