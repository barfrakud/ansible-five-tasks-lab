#!/bin/bash
# =============================================================================
# Bootstrap Common - Wspólna konfiguracja dla wszystkich maszyn
# =============================================================================
# Argumenty:
#   $1 - IP Address
#   $2 - Hostname
#   $3 - Domain
#   $4 - Ansible User
#   $5 - Ansible Password
# =============================================================================

set -euo pipefail

IP_ADDRESS=$1
HOSTNAME=$2
DOMAIN=$3
ANSIBLE_USER=$4
ANSIBLE_PASSWORD=$5

echo "============================================"
echo "Bootstrap Common: ${HOSTNAME}.${DOMAIN}"
echo "IP: ${IP_ADDRESS}"
echo "============================================"

# -----------------------------------------------------------------------------
# System Update (wyłączone dla szybszego provisioningu)
# -----------------------------------------------------------------------------
echo "[1/8] Skipping system update (disabled for faster provisioning)..."
# dnf update -y -q 2>/dev/null || true

# -----------------------------------------------------------------------------
# Base Packages
# -----------------------------------------------------------------------------
echo "[2/8] Installing base packages..."
dnf install -y -q \
    vim \
    wget \
    curl \
    git \
    net-tools \
    bind-utils \
    bash-completion \
    python3 \
    python3-pip \
    tar \
    unzip \
    sshpass \
    rsync \
    tmux \
    tree \
    jq \
    epel-release \
    2>/dev/null || true

# Instalacja btop z EPEL
# echo "[2b/7] Installing btop from EPEL..."
# dnf install -y -q btop 2>/dev/null || true

# -----------------------------------------------------------------------------
# Hostname Configuration
# -----------------------------------------------------------------------------
echo "[3/8] Configuring hostname..."
hostnamectl set-hostname "${HOSTNAME}.${DOMAIN}"

# -----------------------------------------------------------------------------
# Create Ansible User
# -----------------------------------------------------------------------------
echo "[4/8] Creating ansible user..."
if ! id "${ANSIBLE_USER}" &>/dev/null; then
    useradd -m -s /bin/bash -c "Ansible Automation User" "${ANSIBLE_USER}"
    echo "${ANSIBLE_USER}:${ANSIBLE_PASSWORD}" | chpasswd
    echo "  User ${ANSIBLE_USER} created"
else
    echo "  User ${ANSIBLE_USER} already exists"
fi

# -----------------------------------------------------------------------------
# Sudo Configuration
# -----------------------------------------------------------------------------
echo "[5/8] Configuring sudo..."
cat > /etc/sudoers.d/${ANSIBLE_USER} << EOF
# Ansible user - passwordless sudo
${ANSIBLE_USER} ALL=(ALL) NOPASSWD: ALL
EOF
chmod 440 /etc/sudoers.d/${ANSIBLE_USER}

# Validate sudoers
visudo -cf /etc/sudoers.d/${ANSIBLE_USER}

# -----------------------------------------------------------------------------
# SSH Configuration
# -----------------------------------------------------------------------------
echo "[6/8] Configuring SSH..."

# Utwórz katalog .ssh
mkdir -p /home/${ANSIBLE_USER}/.ssh
chmod 700 /home/${ANSIBLE_USER}/.ssh
touch /home/${ANSIBLE_USER}/.ssh/authorized_keys
chmod 600 /home/${ANSIBLE_USER}/.ssh/authorized_keys
chown -R ${ANSIBLE_USER}:${ANSIBLE_USER} /home/${ANSIBLE_USER}/.ssh

# Włącz PasswordAuthentication (potrzebne do początkowej konfiguracji)
sed -i 's/^#*PasswordAuthentication.*/PasswordAuthentication yes/' /etc/ssh/sshd_config
sed -i 's/^#*PubkeyAuthentication.*/PubkeyAuthentication yes/' /etc/ssh/sshd_config

# Restart SSH
systemctl restart sshd

# -----------------------------------------------------------------------------
# Swap Configuration
# -----------------------------------------------------------------------------
echo "[7/8] Configuring swap..."
SWAPFILE="/swapfile"

if ! swapon --show=NAME --noheadings | grep -qx "${SWAPFILE}"; then
    if [ ! -f "${SWAPFILE}" ]; then
        fallocate -l 2G "${SWAPFILE}" 2>/dev/null || dd if=/dev/zero of="${SWAPFILE}" bs=1M count=2048 status=none
        chmod 600 "${SWAPFILE}"
        mkswap "${SWAPFILE}" >/dev/null
    fi

    swapon "${SWAPFILE}" || true
fi

if ! grep -q "^${SWAPFILE} " /etc/fstab; then
    echo "${SWAPFILE} swap swap defaults 0 0" >> /etc/fstab
fi

sysctl -w vm.swappiness=10 >/dev/null
if [ -f /etc/sysctl.conf ]; then
    if grep -q '^vm.swappiness=' /etc/sysctl.conf; then
        sed -i 's/^vm.swappiness=.*/vm.swappiness=10/' /etc/sysctl.conf
    else
        echo 'vm.swappiness=10' >> /etc/sysctl.conf
    fi
fi

echo "  Swap active: $(swapon --show=SIZE --noheadings | xargs echo)"

# -----------------------------------------------------------------------------
# Firewall Configuration (wyłącz dla lab)
# -----------------------------------------------------------------------------
echo "[8/8] Configuring firewall..."

# W środowisku lab wyłączamy firewall dla uproszczenia
# W produkcji NIGDY tego nie rób!
if systemctl is-active --quiet firewalld; then
    systemctl stop firewalld
    systemctl disable firewalld
    echo "  Firewall disabled (LAB ONLY!)"
fi

# -----------------------------------------------------------------------------
# Additional Configuration
# -----------------------------------------------------------------------------

# Timezone
timedatectl set-timezone Europe/Warsaw

# Disable SELinux (dla lab) - w produkcji zostaw enforcing!
# setenforce 0 2>/dev/null || true
# sed -i 's/^SELINUX=.*/SELINUX=permissive/' /etc/selinux/config

# Wyczyść cache dnf
dnf clean all -q 2>/dev/null || true

echo ""
echo "============================================"
echo "Bootstrap Common completed for ${HOSTNAME}"
echo "============================================"
