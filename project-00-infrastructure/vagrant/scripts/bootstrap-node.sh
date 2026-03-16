#!/bin/bash
# =============================================================================
# Bootstrap Managed Node - Konfiguracja Managed Nodes
# =============================================================================
# Argumenty:
#   $1 - Ansible User
# =============================================================================

set -euo pipefail

ANSIBLE_USER=$1

echo "============================================"
echo "Bootstrap Managed Node"
echo "============================================"

# -----------------------------------------------------------------------------
# Ensure Python is installed (required by Ansible)
# -----------------------------------------------------------------------------
echo "[1/3] Ensuring Python is installed..."
dnf install -y -q python3 python3-pip 2>/dev/null || true

# Utwórz symlink jeśli nie istnieje
if [ ! -f /usr/bin/python ]; then
    ln -sf /usr/bin/python3 /usr/bin/python
fi

echo "  Python version: $(python3 --version)"

# -----------------------------------------------------------------------------
# Prepare for Ansible management
# -----------------------------------------------------------------------------
echo "[2/3] Preparing for Ansible management..."

# Upewnij się, że katalog .ssh istnieje z poprawnymi uprawnieniami
mkdir -p /home/${ANSIBLE_USER}/.ssh
chmod 700 /home/${ANSIBLE_USER}/.ssh
touch /home/${ANSIBLE_USER}/.ssh/authorized_keys
chmod 600 /home/${ANSIBLE_USER}/.ssh/authorized_keys
chown -R ${ANSIBLE_USER}:${ANSIBLE_USER} /home/${ANSIBLE_USER}/.ssh

if [ -f /tmp/ansible_lab_ed25519.pub ]; then
    LAB_PUBKEY="$(cat /tmp/ansible_lab_ed25519.pub)"
    if ! grep -qxF "${LAB_PUBKEY}" /home/${ANSIBLE_USER}/.ssh/authorized_keys; then
        printf '%s\n' "${LAB_PUBKEY}" >> /home/${ANSIBLE_USER}/.ssh/authorized_keys
    fi
    chown ${ANSIBLE_USER}:${ANSIBLE_USER} /home/${ANSIBLE_USER}/.ssh/authorized_keys
    rm -f /tmp/ansible_lab_ed25519.pub
    echo "  Shared SSH public key installed"
else
    echo "ERROR: shared lab SSH public key is missing in /tmp" >&2
    exit 1
fi

# -----------------------------------------------------------------------------
# Install useful packages for managed nodes
# -----------------------------------------------------------------------------
echo "[3/3] Installing additional packages..."
dnf install -y -q \
    policycoreutils-python-utils \
    setools-console \
    2>/dev/null || true

echo ""
echo "============================================"
echo "Managed Node Setup Completed"
echo "============================================"
echo ""
echo "This node is ready to be managed by Ansible."
echo "SSH key access from control node is configured."
echo ""
