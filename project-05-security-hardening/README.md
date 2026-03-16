# Project 5: Security Operations Center (SOC) & Compliance

## Project Description

This project implements a **dedicated Security Server (`node5`)** together with a broader security and compliance stack for the infrastructure built in Projects 00-04.

**Core design principle:** this project is **self-contained**. Its Ansible configuration lives inside `project-05` and minimizes direct coupling with earlier projects. Earlier nodes are affected only where required for agent installation and hardening.

### Project Scope

- **Dedicated Security Server (`node5`)** for SIEM, dashboards, and security services
- **System hardening** for `node1`-`node4` aligned with CIS-style and NIST-oriented practices
- **Compliance scanning** with OpenSCAP and Lynis
- **SIEM stack** using Loki and Wazuh on a dedicated server
- **Security agents** on `node1`-`node4` such as Promtail and Wazuh Agent
- **Incident response and security operations workflows**

---

## Why a Dedicated Security Server?

| Aspect | SOC on `node3` (monitoring) | SOC on `node5` (dedicated) |
|--------|------------------------------|-----------------------------|
| Separation of duties | Poor | Strong |
| Blast radius | Shared failure domain | Isolated security plane |
| Auditability | Mixed operational responsibilities | Dedicated audit target |
| Scalability | Constrained by monitoring workload | Independently scalable |
| Enterprise realism | Low | High |

---

## High-Level Architecture

```text
┌──────────────────────────────────────────────────────────────────────────────┐
│                           SECURITY ARCHITECTURE                              │
│                                                                              │
│  node1-node4                                                                 │
│  ├── hardened operating systems                                              │
│  ├── Promtail agents                                                         │
│  ├── Wazuh agents                                                            │
│  ├── OpenSCAP                                                                │
│  ├── Lynis                                                                   │
│  ├── auditd                                                                  │
│  ├── AIDE                                                                    │
│  └── fail2ban                                                                │
│                                                                              │
│                             ▼                                                │
│                         node5 (10.28.0.205)                                  │
│                         security.lab.local                                   │
│                         ├── Loki                                              │
│                         ├── Wazuh Manager                                     │
│                         ├── Grafana                                           │
│                         └── Alertmanager                                      │
└──────────────────────────────────────────────────────────────────────────────┘
```

### `node5` Security Server Specification

| Property | Value |
|----------|-------|
| Hostname | `security.lab.local` |
| IP | `10.28.0.205` |
| CPU | 2 vCPU |
| Memory | 4 GB |
| Role | Security / SOC / Compliance |

### Components on `node5`

- Loki
- Wazuh Manager
- Grafana with security dashboards
- Alertmanager
- collected reports and compliance outputs

### Agents on `node1`-`node4`

- Promtail
- Wazuh Agent

---

## Project Goal

Deliver a practical security operations and compliance baseline for the full lab:

- centralize security telemetry
- harden Linux hosts
- validate compliance posture
- detect suspicious behavior
- provide a dedicated security operations node

### Compliance and Audit Tooling

- **OpenSCAP** for benchmark-based compliance scanning
- **Lynis** for hardening-oriented auditing
- **auditd** for event auditing
- **AIDE** for file integrity monitoring
- **fail2ban** for SSH abuse protection

### SIEM Stack on `node5`

- **Loki** for log collection and query
- **Promtail** on source nodes
- **Wazuh Manager** for agent-driven security visibility
- **Grafana** for security dashboards
- **Alertmanager** for alert fan-out

## Business Scenario

> The company now operates a web tier, monitoring tier, backup tier, and shared infrastructure. Security requirements have grown beyond basic administration. The organization needs a dedicated security platform for log collection, compliance verification, baseline hardening, and security event visibility, while maintaining separation between operations and security functions.

### Production-Oriented Operating Model

This project intentionally follows an enterprise-like pattern:

- dedicated security server
- staged hardening
- baseline scan before remediation
- post-hardening validation
- agent-based telemetry collection
- rollback awareness through earlier backup capabilities

---

## Learning Value

### Cybersecurity Competencies

| Area | Skills |
|------|--------|
| **Security Hardening** | Kernel, SSH, PAM, firewall, service-layer hardening |
| **Compliance** | OpenSCAP, Lynis, benchmark interpretation |
| **Linux Security** | SELinux, `auditd`, AIDE, `fail2ban` |
| **SIEM** | Loki, Promtail, Wazuh, dashboarding |
| **Detection Engineering** | Alerting, audit data, failed-login visibility |
| **Security Operations** | Staged rollout, validation, incident-oriented telemetry |

### Practical Scenarios

- hardening production-like Linux servers
- collecting centralized security telemetry
- measuring compliance before and after remediation
- validating service availability after security changes
- maintaining a dedicated security operations plane

---

## Project Structure

```text
project-05-security-hardening/
├── README.md
├── ansible/
│   ├── inventory/
│   ├── group_vars/
│   ├── playbooks/
│   ├── roles/
│   ├── files/
│   └── templates/
└── docs/
```

---

## Key Configurations

The project includes:

- dedicated inventory for `node1`-`node5`
- security-server playbooks for `node5`
- agent deployment playbooks for `node1`-`node4`
- hardening playbooks split into implementation phases
- compliance and reporting playbooks

---

## Deployment Instructions

### Phase 0: Provision the Security Server (`node5`)

```bash
cd project-05-security-hardening

# Option A: Vagrant-managed lab
vagrant up node5

# Option B: Manual VM provisioning
# - Rocky Linux 9 / RHEL 9 compatible OS
# - IP: 10.28.0.205
# - Hostname: security.lab.local
# - 2 vCPU, 4 GB RAM, 50 GB disk
```

Then:

```bash
cd ansible
ansible all -m ping
ansible-playbook playbooks/00-security-server-provision.yml
```

### Phase 1: Security Server Setup (`node5`)

```bash
ansible-playbook playbooks/01-loki-install.yml
ansible-playbook playbooks/02-wazuh-manager.yml
ansible-playbook playbooks/03-security-grafana.yml
ansible-playbook playbooks/04-alertmanager.yml
```

### Phase 2: Deploy Agents to `node1`-`node4`

Take a backup first:

```bash
cd ../project-03-backup-dr/ansible
ansible-playbook playbooks/backup-now.yml
cd ../../project-05-security-hardening/ansible
```

Deploy the agents:

```bash
ansible-playbook playbooks/10-promtail-agents.yml
ansible-playbook playbooks/11-wazuh-agents.yml
ansible node5 -m shell -a "/var/ossec/bin/agent_control -l"
```

### Phase 3: Compliance Tools on `node1`-`node5`

```bash
ansible-playbook playbooks/20-openscap-install.yml
ansible-playbook playbooks/21-openscap-scan.yml
ansible-playbook playbooks/22-lynis-install.yml
ansible-playbook playbooks/23-lynis-audit.yml
ansible-playbook playbooks/24-compliance-report.yml
```

### Phase 4: Hardening `node1`-`node4` in Stages

Run each stage carefully and validate after each change:

```bash
ansible-playbook playbooks/30-kernel-hardening.yml --check --diff
ansible-playbook playbooks/30-kernel-hardening.yml

ansible-playbook playbooks/31-selinux.yml

ansible-playbook playbooks/32-firewall.yml -l node1
ansible-playbook playbooks/32-firewall.yml -l node2
ansible-playbook playbooks/32-firewall.yml -l node3
ansible-playbook playbooks/32-firewall.yml -l node4
ansible-playbook playbooks/32-firewall.yml -l node5

ansible-playbook playbooks/33-ssh-hardening.yml
ansible-playbook playbooks/34-pam-hardening.yml
ansible-playbook playbooks/35-service-hardening.yml
ansible-playbook playbooks/36-cis-remediation.yml
```

### Phase 5: Detection Controls on `node1`-`node4`

```bash
ansible-playbook playbooks/40-auditd.yml
ansible-playbook playbooks/41-aide.yml
ansible-playbook playbooks/42-fail2ban.yml
```

### Phase 6: Post-Hardening Compliance Validation

```bash
ansible-playbook playbooks/21-openscap-scan.yml
ansible-playbook playbooks/23-lynis-audit.yml
ansible-playbook playbooks/24-compliance-report.yml
```

Expected report locations include:

- `/var/log/oscap/cis-report-*.html`
- `/var/log/lynis/report-*.dat`

---

## Success Criteria

### Security Server (`node5`)

| Control | Verification |
|---------|--------------|
| `node5` reachable | `ansible node5 -m ping` |
| Loki healthy | `curl http://10.28.0.205:3100/ready` |
| Wazuh Manager active | `systemctl status wazuh-manager` |
| Grafana reachable | `curl http://10.28.0.205:3000` |
| Alertmanager reachable | `curl http://10.28.0.205:9093` |

### Agents on `node1`-`node4`

| Control | Verification |
|---------|--------------|
| Promtail active | `systemctl status promtail` |
| Wazuh Agent active | `systemctl status wazuh-agent` |
| Agent registered on `node5` | `/var/ossec/bin/agent_control -l` on `node5` |

### Compliance

| Metric | Target |
|--------|--------|
| CIS benchmark score | > 90% |
| NIST-oriented profile score | > 85% |
| Lynis hardening index | > 75 |

### Host Hardening

- [ ] SELinux enforcing on all nodes
- [ ] `firewalld` active on all nodes
- [ ] SSH configured for key-based authentication
- [ ] `auditd` active
- [ ] AIDE baseline or validation available
- [ ] `fail2ban` active where applicable

### SIEM Data Flow

- [ ] `node1` logs arrive in Loki
- [ ] `node2` logs arrive in Loki
- [ ] `node3` logs arrive in Loki
- [ ] `node4` logs arrive in Loki
- [ ] Wazuh alerts are visible through dashboards or manager output

---

## Verification and Troubleshooting

### OpenSCAP

```bash
oscap info /usr/share/xml/scap/ssg/content/ssg-rhel9-ds.xml

sudo oscap xccdf eval \
  --profile xccdf_org.ssgproject.content_profile_cis \
  --results /tmp/cis-results.xml \
  --report /tmp/cis-report.html \
  /usr/share/xml/scap/ssg/content/ssg-rhel9-ds.xml

sudo oscap xccdf eval \
  --profile xccdf_org.ssgproject.content_profile_ospp \
  --results /tmp/nist-results.xml \
  --report /tmp/nist-report.html \
  /usr/share/xml/scap/ssg/content/ssg-rhel9-ds.xml
```

### Lynis

```bash
sudo lynis audit system
sudo lynis audit system --quick
grep "hardening_index" /var/log/lynis-report.dat
grep "suggestion" /var/log/lynis-report.dat
```

### Loki / SIEM

```bash
curl -s http://10.28.0.205:3100/ready
curl -s http://10.28.0.205:3100/metrics | head -20
curl -s http://localhost:9080/targets
```

Query Loki:

```bash
curl -G -s "http://10.28.0.205:3100/loki/api/v1/query" \
  --data-urlencode 'query={job="security"}' | jq
```

### SELinux

```bash
getenforce
sestatus
sudo ausearch -m avc -ts recent
sudo sealert -a /var/log/audit/audit.log
sudo audit2allow -a -M mypolicy
sudo semodule -i mypolicy.pp
```

### Audit

```bash
sudo ausearch -k identity -ts today
sudo ausearch -m USER_LOGIN -ts today
sudo aureport --summary
sudo aureport --login --summary
sudo aureport --failed --summary
```

### Firewall

```bash
sudo firewall-cmd --state
sudo firewall-cmd --list-all
sudo journalctl -u firewalld
```

### Wazuh

```bash
sudo systemctl status wazuh-manager
sudo /var/ossec/bin/agent_control -l
sudo tail -f /var/ossec/logs/alerts/alerts.json | jq
sudo systemctl status wazuh-agent
```

---

## Grafana Dashboards on `node5`

The project includes security-oriented Grafana dashboards such as:

- **Security Overview**
- **Compliance Status**
- **SIEM Logs**

Typical panels include:

- failed SSH logins
- SELinux denials
- firewall blocks
- compliance score trends
- Lynis hardening trends
- top security events

---

## Integration with Earlier Projects

```text
Project 0 -> provides base infrastructure
Project 1 -> supplies web and database workloads to harden
Project 2 -> complements security monitoring with operations monitoring
Project 3 -> provides backups before hardening and for security-related data
Project 4 -> complements access control and SSH policy
Project 5 -> adds node5 and applies security controls across the estate
```

---

## Standalone Project Design

| Aspect | Earlier Projects | Project 5 |
|--------|------------------|-----------|
| Inventory | shared or project-scoped | own security-focused inventory |
| New server | no dedicated security node | `node5` |
| Impact on `node1`-`node4` | operational roles | agent install + hardening |
| Configuration ownership | distributed | self-contained in `project-05/ansible/` |

### Minimal-Interference Principle

Project 5 does **not** directly depend on modifying files inside Projects 00-04. Instead, it:

- introduces `node5`
- deploys security agents to `node1`-`node4`
- applies hardening to existing nodes
- keeps its configuration inside `project-05/ansible/`

---

## Reference Documentation

### Standards and Frameworks

- [NIST Cybersecurity Framework (CSF)](https://www.nist.gov/cyberframework)
- [NIST SP 800-53 Rev. 5](https://csrc.nist.gov/publications/detail/sp/800-53/rev-5/final)
- [CIS Controls v8](https://www.cisecurity.org/controls)
- [CIS Benchmark for RHEL 9](https://www.cisecurity.org/benchmark/red_hat_linux)

### Compliance Tools

- [OpenSCAP](https://www.open-scap.org/)
- [SCAP Security Guide](https://github.com/ComplianceAsCode/content)
- [Lynis](https://cisofy.com/lynis/)

### SIEM and HIDS

- [Grafana Loki](https://grafana.com/oss/loki/)
- [Promtail](https://grafana.com/docs/loki/latest/clients/promtail/)
- [Wazuh](https://wazuh.com/)
- [Wazuh Documentation](https://documentation.wazuh.com/)

### Red Hat Security

- [RHEL 9 Security Hardening Guide](https://access.redhat.com/documentation/en-us/red_hat_enterprise_linux/9/html/security_hardening/)
- [SELinux User Guide](https://access.redhat.com/documentation/en-us/red_hat_enterprise_linux/9/html/using_selinux/)
- [RHEL 9 Audit System](https://access.redhat.com/documentation/en-us/red_hat_enterprise_linux/9/html/security_hardening/auditing-the-system_security-hardening)
