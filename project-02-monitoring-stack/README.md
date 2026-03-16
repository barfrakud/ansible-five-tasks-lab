# Project 2: Monitoring Stack - Prometheus & Grafana

## Project Description

This project deploys a complete monitoring stack with Ansible, centered around Prometheus and Grafana. The environment is designed to provide real-time visibility into infrastructure health, service availability, and operating system metrics across the lab environment.

## Project Goal

Build a complete monitoring platform for the lab:

- **Prometheus** for metric collection and storage
- **Grafana** for dashboards and visualization
- **Node Exporter** for system metrics such as CPU, memory, storage, and networking
- **Apache Exporter** for web-tier metrics from Project 1
- **MySQL Exporter** for MariaDB metrics from Project 1
- **Alertmanager** for alert routing and notifications

## Business Scenario

> The operations team requires real-time visibility into infrastructure state, application behavior, and service saturation. The platform must provide dashboards, threshold-based alerting, and the ability to scale as new servers are added.

### Integration with Project 1

This project monitors the infrastructure deployed in **Project 1**:

| Server | Service | Exporter | Metrics |
|--------|---------|----------|---------|
| `node1` | Apache | `apache_exporter` | requests, workers, uptime |
| `node2` | MariaDB | `mysqld_exporter` | queries, connections, replication-related metrics |
| `node1`, `node2`, `node3` | OS-level telemetry | `node_exporter` | CPU, memory, disk, network |

> **Requirement:** Deploy **Project 1** before running this project.

---

## Learning Value

### What You Will Learn

| Area | Skills |
|------|--------|
| **Prometheus** | Pull-based monitoring, targets, jobs, scraping, PromQL |
| **Grafana** | Dashboards, provisioning, data sources, alert visualization |
| **Node Exporter** | Host-level metrics collection |
| **Alertmanager** | Routing, receivers, alert lifecycle |
| **Ansible** | Role-based deployments, handlers, templates, service orchestration |
| **systemd** | Custom services and unit management |
| **firewalld** | Port exposure and source restrictions |
| **Networking** | Monitoring traffic flow between nodes |

---

## Architecture

```text
┌──────────────────────────────────────────────────────────────────────────────┐
│                        Bridged Network: 10.28.0.0/24                         │
│                                                                              │
│  control (10.28.0.200)                                                       │
│  └── ansible-playbook site.yml                                               │
│                                                                              │
│  node1 (10.28.0.201)              node2 (10.28.0.202)                        │
│  ├── Apache                       ├── MariaDB                                │
│  ├── node_exporter :9100         ├── node_exporter :9100                     │
│  └── apache_exporter :9117       └── mysqld_exporter :9104                   │
│                                                                              │
│                           node3 (10.28.0.203)                                │
│                           ├── Prometheus :9090                               │
│                           ├── Grafana :3000                                  │
│                           ├── Alertmanager :9093                             │
│                           ├── Blackbox Exporter :9115                        │
│                           └── Mailhog :8025                                  │
└──────────────────────────────────────────────────────────────────────────────┘
```

---

## Project Structure

```text
project-02-monitoring-stack/
├── README.md
├── how-it-works.md
├── ansible/
│   ├── ansible.cfg
│   ├── inventory/
│   │   ├── hosts.yml
│   │   └── group_vars/
│   │       ├── all.yml
│   │       ├── monitoring.yml
│   │       └── nodes.yml
│   ├── playbooks/
│   │   ├── site.yml
│   │   ├── monitoring-server.yml
│   │   └── node-exporters.yml
│   ├── roles/
│   │   ├── prometheus/
│   │   ├── grafana/
│   │   ├── alertmanager/
│   │   ├── node_exporter/
│   │   ├── apache_exporter/
│   │   ├── mysqld_exporter/
│   │   ├── blackbox_exporter/
│   │   ├── lamp_monitoring_prep/
│   │   └── mailhog/
│   └── vault/
│       ├── secrets.yml.example
│       └── README.md
└── docs/
    ├── promql-cheatsheet.md
    ├── alerting-guide.md
    └── troubleshooting.md
```

---

## Deployment Instructions

### Prerequisites

1. **Project 0 infrastructure** is running
2. **Project 1** is already deployed
3. **node3** is enabled and available as the monitoring node
4. **control** (`10.28.0.200`) has Ansible installed
5. SSH connectivity is already configured by Project 0

### Recommended Execution Order

```text
Project 0 (infrastructure)
    └── Project 1 (LAMP Stack)
            └── Project 2 (Monitoring Stack)
```

### Step 0: Enable `node3` in the Infrastructure

Edit `project-00-infrastructure/vagrant/config.yaml` and set `node3.enabled: true`.

Expected machine entry:

```yaml
- name: node3
  hostname: node3
  ip: "10.28.0.203"
  memory: 2048
  cpus: 1
  role: managed
  description: "Monitoring Server - Prometheus, Grafana"
  enabled: true
```

Then start the node:

```powershell
cd project-00-infrastructure/vagrant
vagrant up node3
```

> With the current Project 0 implementation, you do **not** need an extra manual SSH bootstrap step. `control`, `node1`, `node2`, and `node3` receive the required SSH configuration during standard Vagrant provisioning.

### Step 1: Copy the Project to the Control Node

**Option A - recommended**

```powershell
cd project-00-infrastructure/vagrant
vagrant ssh control
```

Then:

```bash
sudo su - ansible
git clone <repo-url>
cd <repo-name>/project-02-monitoring-stack/ansible
```

**Option B - direct SCP from Windows**

```powershell
scp -r project-02-monitoring-stack ansible@10.28.0.200:~/
```

**Option C - direct SSH and clone**

```bash
ssh ansible@10.28.0.200
git clone <repo-url>
cd <repo-name>/project-02-monitoring-stack/ansible
```

> If direct `ssh/scp ansible@10.28.0.200` from Windows does not work reliably in your network, use Option A with `vagrant ssh control`.

### Step 2: Configure Vault

```bash
cd ~/project-02-monitoring-stack/ansible

echo "your-vault-password" > ~/.vault_pass
chmod 600 ~/.vault_pass

# Fix permissions if copied via SCP
chmod 755 vault/

cp vault/secrets.yml.example vault/secrets.yml

# Optional: change the default Grafana password
vim vault/secrets.yml

ansible-vault encrypt vault/secrets.yml
```

### Step 3: Validate Connectivity

```bash
ansible all -m ping
```

Expected result:

```text
node1 | SUCCESS => { "ping": "pong" }
node2 | SUCCESS => { "ping": "pong" }
node3 | SUCCESS => { "ping": "pong" }
```

### Step 4: Run the Playbook

```bash
# Dry run
ansible-playbook playbooks/site.yml --check --diff

# Full deployment
ansible-playbook playbooks/site.yml
```

You can also run selected playbooks:

```bash
ansible-playbook playbooks/monitoring-server.yml
ansible-playbook playbooks/node-exporters.yml
ansible-playbook playbooks/site.yml --tags "prometheus"
ansible-playbook playbooks/site.yml --tags "grafana"
```

---

## Deployment Verification

### Validate from the Control Node

```bash
# Grafana
curl -s -o /dev/null -w "%{http_code}" http://10.28.0.203:3000/api/health

# Alertmanager
curl -s http://10.28.0.203:9093/api/v2/status | jq '.cluster.status'

# Mailhog
curl -s http://10.28.0.203:8025/api/v2/messages | jq '.total'
```

Expected values:

- Grafana health endpoint -> `200`
- Alertmanager cluster status -> `"ready"`
- Mailhog message count -> `0` or higher

### Validate from `node3`

```bash
ssh ansible@10.28.0.203

curl -s http://localhost:9090/api/v1/targets | \
  jq '.data.activeTargets[] | {instance: .labels.instance, health: .health}'
```

Expected health entries:

- `prometheus`
- `grafana`
- `alertmanager`
- `node1`
- `node2`
- `node3`

All should be `up`.

> `node_exporter` on `node1` and `node2` is intentionally exposed only to `node3` through firewall rich rules.

### Validate from a Browser

1. **Prometheus**: `http://10.28.0.203:9090`
2. **Grafana**: `http://10.28.0.203:3000`
3. **Alertmanager**: `http://10.28.0.203:9093`
4. **Mailhog**: `http://10.28.0.203:8025`

### Service Verification

```bash
# On node3
ssh ansible@10.28.0.203
sudo systemctl status prometheus grafana-server alertmanager node_exporter mailhog

# On monitored nodes
ssh ansible@10.28.0.201
sudo systemctl status node_exporter
```

### Metrics Verification

Run the following example PromQL queries in the Prometheus UI:

```text
100 - (avg by(instance) (irate(node_cpu_seconds_total{mode="idle"}[5m])) * 100)
node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes * 100
node_filesystem_avail_bytes{mountpoint="/"} / node_filesystem_size_bytes{mountpoint="/"} * 100
```

Additional checks:

- `probe_success{instance="http://company.lab.local"} = 1`
- `probe_success{instance="http://blog.lab.local"} = 1`
- `probe_success{instance="http://shop.lab.local"} = 1`
- Apache exporter metrics should be present for `node1`
- MySQL exporter metrics should be present for `node2`

### Alert and Mailhog Test

```bash
ssh ansible@10.28.0.201
stress --cpu 4 --timeout 600
```

Expected behavior:

1. After several minutes, `HighCpuUsage` should enter `FIRING`
2. Alertmanager should deliver a notification to Mailhog
3. Once the stress test ends, the alert should transition to `RESOLVED`

### Idempotency Check

```bash
ansible-playbook playbooks/site.yml
```

The follow-up run should ideally converge with `changed=0`.

---

## Success Criteria

### Core Functionality

- [ ] Prometheus is running and scraping targets
- [ ] Grafana is available and dashboards are provisioned
- [ ] Alertmanager is available
- [ ] Node Exporter runs on all monitored nodes
- [ ] Mailhog is reachable on the monitoring server

### Project 1 Integration

- [ ] Apache Exporter works on `node1`
- [ ] MySQL Exporter works on `node2`
- [ ] Blackbox checks validate the websites from Project 1

### Security

- [ ] Exporter ports are restricted appropriately
- [ ] `node_exporter` on monitored nodes is reachable only from the monitoring node
- [ ] Only required ports are opened in the firewall

### Verification Commands

```bash
ansible monitoring -m shell -a "systemctl is-active prometheus grafana-server alertmanager mailhog"
ansible monitoring -m shell -a "sudo firewall-cmd --list-ports"
ssh ansible@10.28.0.203 "curl -s http://localhost:9090/api/v1/targets | jq '.data.activeTargets | length'"
```

---

## Troubleshooting

Use:

- `docs/troubleshooting.md`
- `docs/promql-cheatsheet.md`
- `docs/alerting-guide.md`

---

## Reference Documentation

- [Prometheus Documentation](https://prometheus.io/docs/)
- [Grafana Documentation](https://grafana.com/docs/)
- [Alertmanager Documentation](https://prometheus.io/docs/alerting/latest/alertmanager/)
- [Node Exporter Documentation](https://github.com/prometheus/node_exporter)
