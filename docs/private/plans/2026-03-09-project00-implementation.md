# Plan implementacji: Projekt 00 — Automatyczne przygotowanie infrastruktury Lab

**Data:** 2026-03-09
**Status:** Zrealizowany

---

## Co chcę osiągnąć

Jednym poleceniem (`vagrant up`) uruchomić kompletne środowisko laboratoryjne: do 6 maszyn wirtualnych AlmaLinux 9 z Ansible Control Node, skonfigurowaną siecią bridged i automatycznie rozpropagowanymi kluczami SSH.

## Po co to robię

- Fundament pod wszystkie kolejne projekty (01-05)
- Nauka Infrastructure as Code (Vagrant + VirtualBox)
- Powtarzalność — każdy może odtworzyć środowisko identycznie
- Portfolio — pokazanie umiejętności budowania lab od zera

## Kroki implementacji

1. **Vagrantfile** — multi-machine z providerem VirtualBox
   - 6 maszyn: control + node1-5
   - AlmaLinux 9 (RHEL-compatible)
   - Bridged network (10.28.0.0/24) — dostęp z sieci lokalnej

2. **config.yaml** — parametryzacja środowiska
   - Definicja maszyn (RAM, CPU, IP, rola)
   - Flaga `enabled` per node — modułowe uruchamianie
   - Profile zasobów (minimalny → pełny)

3. **Bootstrap scripts:**
   - `bootstrap-common.sh` — hostname, /etc/hosts, pakiety, Python 3.13
   - `bootstrap-control.sh` — Ansible 2.20 z GitHub, kolekcje, ansible.cfg
   - `bootstrap-node.sh` — użytkownik ansible, sudo NOPASSWD

4. **SSH key distribution:**
   - Automatyczna dystrybucja kluczy po `vagrant up` ostatniej maszyny
   - Trigger provisioner: `Distribute SSH Keys` + `Verify Ansible Connectivity`

5. **Sekwencyjne uruchamianie:**
   - Projekty 01-02: control + node1 + node2 (~3.5 GB RAM)
   - Projekt 03: + node3 (~5 GB)
   - Projekt 04: + node4 (~6 GB)
   - Projekt 05: + node5 (~10 GB)

## Ryzyka

- Bridged network może nie działać na wszystkich hostach (zależy od interfejsu)
- Hyper-V na Windows koliduje z VirtualBox
- Pobieranie AlmaLinux box może trwać długo przy wolnym internecie

## Kryteria zakończenia

- `vagrant up` kończy się bez błędów
- `ansible all -m ping` zwraca SUCCESS
- Użytkownik `ansible` ma sudo NOPASSWD na wszystkich nodach
- SSH bez hasła z control do node1-5
