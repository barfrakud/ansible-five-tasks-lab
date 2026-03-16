# Learning Guide: Projekt 00 — Automatyczne przygotowanie infrastruktury Lab

## 1. Co robimy i dlaczego

Zanim zaczniesz cokolwiek automatyzować z Ansible, potrzebujesz serwerów. W produkcji dostajesz je od zespołu infrastruktury lub z chmury. W lab tworzysz je sam. Ten projekt buduje kompletne środowisko laboratoryjne jednym poleceniem — 6 maszyn wirtualnych z siecią, SSH i Ansible gotowym do pracy.

---

## 2. Kluczowe koncepty

### Infrastructure as Code (IaC)
**Analogia:** Wyobraź sobie, że zamiast ręcznie meblować mieszkanie (instalować OS, konfigurować sieć, tworzyć użytkowników), masz dokładny plan architektoniczny. Dajesz go robotowi (Vagrant) i on buduje identyczne mieszkanie za każdym razem.

IaC oznacza, że infrastruktura jest opisana w plikach (Vagrantfile, config.yaml), wersjonowana w Git i powtarzalna. Jeśli coś zepsujesz — `vagrant destroy -f && vagrant up` i masz czyste środowisko w minuty.

### Vagrant — orkiestrator VM
**Analogia:** Vagrant to jak pilot do telewizora. Nie budujesz telewizora (VirtualBox robi VM), ale pilotem włączasz, wyłączasz, przełączasz kanały. Vagrant mówi VirtualBox: „stwórz 6 maszyn z takimi parametrami".

Kluczowe pojęcia:
- **Box** — obraz systemu (AlmaLinux 9). Jak template w chmurze
- **Provider** — hypervisor (VirtualBox). Gdzie VM jest uruchamiana
- **Provisioner** — skrypt wykonywany po starcie VM (bootstrap scripts)
- **Multi-machine** — wiele VM w jednym Vagrantfile

```ruby
# Vagrant tworzy VM z parametrów config.yaml
config.vm.define machine["name"] do |node|
  node.vm.box = "almalinux/9"
  node.vm.network "public_network", ip: machine["ip"]
  node.vm.provision "shell", path: "scripts/bootstrap-common.sh"
end
```

### Bridged Network vs NAT vs Host-Only
**Analogia:**
- **NAT** — jak internet przez router domowy. VM widzi internet, ale nikt z zewnątrz nie widzi VM
- **Host-Only** — jak sieć lokalna bez internetu. Host widzi VM, VM widzi host, ale nie widzi internetu
- **Bridged** — jak podłączenie VM kablem do tego samego routera co host. VM dostaje IP z sieci lokalnej, widoczna dla wszystkich urządzeń

W tym projekcie używamy **Bridged** (10.28.0.0/24), bo chcemy:
- Dostęp z Windows do VM po SSH
- Dostęp z przeglądarki do stron WWW i Grafany
- Komunikację między VM jak w prawdziwym data center

### Provisioning — bootstrap scripts
**Analogia:** Provisioning to jak pierwszy dzień w nowej pracy. Dostajesz komputer (VM), ale musisz zainstalować narzędzia (pakiety), skonfigurować email (hostname, /etc/hosts), dostać kartę dostępu (SSH keys).

Trzy skrypty, trzy role:
1. **bootstrap-common.sh** — dla WSZYSTKICH maszyn (hostname, /etc/hosts, Python 3.13, pakiety bazowe)
2. **bootstrap-control.sh** — tylko control node (Ansible 2.20, kolekcje, ansible.cfg)
3. **bootstrap-node.sh** — managed nodes (użytkownik `ansible`, sudo NOPASSWD)

### SSH Key Distribution
**Analogia:** Control node to szef. Żeby mógł wydawać polecenia (Ansible) pracownikom (node1-5), potrzebuje klucz do ich biur (SSH key w authorized_keys).

Workflow:
1. Control node generuje parę kluczy SSH (klucz prywatny + publiczny)
2. Klucz publiczny jest kopiowany na node1-5 do `/home/ansible/.ssh/authorized_keys`
3. Teraz `ansible all -m ping` działa bez hasła

### Modułowe uruchamianie
**Analogia:** Nie musisz włączać wszystkich świateł w domu naraz. Włączasz salon (node1-2 do projektu 01), potem kuchnię (node3 do monitoringu), potem garaż (node4 do backupu).

Flaga `enabled: true/false` w config.yaml kontroluje które node'y uruchomić. Oszczędza RAM:
- Minimalny: 3.5 GB (control + node1 + node2)
- Pełny: 10 GB (wszystkie 6 maszyn)

---

## 3. Co się dzieje krok po kroku

Po uruchomieniu `vagrant up`:

1. **Vagrant czyta** Vagrantfile i config.yaml
2. **Dla każdej enabled maszyny:**
   - Pobiera box AlmaLinux 9 (pierwszy raz)
   - Tworzy VM w VirtualBox z zadanym RAM/CPU
   - Konfiguruje sieć bridged z statycznym IP
   - Uruchamia `bootstrap-common.sh` (hostname, pakiety, Python)
   - Dla control: `bootstrap-control.sh` (Ansible)
   - Dla node: `bootstrap-node.sh` (user ansible, sudo)
3. **Trigger po ostatniej maszynie:**
   - `Distribute SSH Keys` — kopiuje klucz publiczny na wszystkie node'y
   - `Verify Ansible Connectivity` — `ansible all -m ping`

---

## 4. Oczekiwany wynik

- `vagrant status` → all running
- `vagrant ssh control` → shell na control node
- `ansible --version` → Ansible 2.20.0
- `ansible all -m ping` → SUCCESS na wszystkich nodach
- `ssh ansible@10.28.0.201` → logowanie bez hasła z control node
- Ping między maszynami: `ping 10.28.0.201` z dowolnej VM

---

## 5. Dlaczego to ważne w produkcji

- **Powtarzalność** — nowy członek zespołu uruchamia `vagrant up` i ma identyczne środowisko
- **Testowanie** — testujesz playbooki na lab, nie na produkcji
- **CI/CD** — pipeline może automatycznie tworzyć i niszczyć środowisko testowe
- **Dokumentacja** — Vagrantfile + config.yaml TO dokumentacja infrastruktury
- **Snapshoty** — `vagrant snapshot save` przed ryzykowną zmianą, `restore` jeśli zepsute

---

## 6. Co musisz umieć wytłumaczyć

1. Czym jest Infrastructure as Code i jakie ma zalety? (powtarzalność, wersjonowanie, audytowalność)
2. Jak działa Vagrant i jaka jest jego relacja z VirtualBox? (orkiestrator vs hypervisor)
3. Czym różni się Bridged od NAT i Host-Only? (widoczność w sieci)
4. Jak działa provisioning w Vagrant? (shell scripts, kolejność, idempotentność)
5. Jak Ansible łączy się z managed nodes? (SSH keys, user ansible, sudo NOPASSWD)
6. Co to jest inventory i jak Ansible wie z jakimi serwerami pracować?
7. Dlaczego Python jest wymagany na managed nodes? (Ansible modules wykonują się w Pythonie)

---

## 7. Najczęstsze błędy

1. **Bridged network nie działa** — VirtualBox nie widzi interfejsu sieciowego. Sprawdź `VBoxManage list bridgedifs`
2. **Hyper-V koliduje z VirtualBox** — na Windows: `bcdedit /set hypervisorlaunchtype off` + restart
3. **SSH keys nie skopiowane** — uruchom ręcznie: `vagrant provision control --provision-with "Distribute SSH Keys"`
4. **Za mało RAM** — nie uruchamiaj node5 (4GB) jeśli masz 8GB RAM total. Używaj profili minimalnych
5. **Ansible nie znajduje Python** — sprawdź `ansible_python_interpreter` w inventory
6. **Vagrant box nie pobiera się** — ręcznie: `vagrant box add almalinux/9 --provider virtualbox`
