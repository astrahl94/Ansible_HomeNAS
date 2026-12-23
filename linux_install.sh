#!/usr/bin/env bash

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="${SCRIPT_DIR}"
REQUIREMENTS_FILE="${SCRIPT_DIR}/requirements.yml"
if [[ ! -f "${REQUIREMENTS_FILE}" ]]; then
    REQUIREMENTS_FILE="$(cd "${SCRIPT_DIR}/.." && pwd)/requirements.yml"
fi
VENV_DIR="${PROJECT_DIR}/.venv"
ANSIBLE_BIN="${VENV_DIR}/bin"

log() {
    printf "\n\033[1;34m[INFO]\033[0m %s\n" "$1"
}

success() {
    printf "\033[1;32m[ OK ]\033[0m %s\n" "$1"
}

error() {
    printf "\033[1;31m[ERROR]\033[0m %s\n" "$1" >&2
    exit 1
}

command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# --------------------------------------------------
# 1. Check Linux and package manager
# --------------------------------------------------

[[ "$(uname -s)" == "Linux" ]] || error "This script is intended for Linux."

log "Detecting package manager..."

SUDO=""
if [[ "${EUID}" -ne 0 ]]; then
    command_exists sudo || error "Run as root or install sudo."
    SUDO="sudo"
fi

if command_exists apt-get; then
    PKG_MANAGER="apt"
    PACKAGES=(python3 python3-venv python3-pip sshpass)
    install_packages() {
        ${SUDO} apt-get update
        ${SUDO} env DEBIAN_FRONTEND=noninteractive apt-get install -y "$@"
    }
elif command_exists dnf; then
    PKG_MANAGER="dnf"
    PACKAGES=(python3 python3-pip sshpass)
    install_packages() {
        ${SUDO} dnf install -y "$@"
    }
elif command_exists pacman; then
    PKG_MANAGER="pacman"
    PACKAGES=(python python-pip sshpass)
    install_packages() {
        ${SUDO} pacman -Sy --needed --noconfirm "$@"
    }
elif command_exists zypper; then
    PKG_MANAGER="zypper"
    PACKAGES=(python3 python3-pip sshpass)
    install_packages() {
        ${SUDO} zypper --non-interactive install "$@"
    }
else
    error "Unsupported distribution: no apt, dnf, pacman or zypper found."
fi

success "Package manager detected: ${PKG_MANAGER}"

# --------------------------------------------------
# 2. Install system packages (Python, venv, sshpass)
# --------------------------------------------------

# sshpass lets Ansible connect with a password (needed until the SSH key is deployed).
log "Installing system packages: ${PACKAGES[*]}..."
install_packages "${PACKAGES[@]}"

success "System packages installed."

# --------------------------------------------------
# 3. Install Ansible in the project
# --------------------------------------------------

if [[ ! -x "${VENV_DIR}/bin/python" ]]; then
    log "Creating project-local Python environment..."
    python3 -m venv "${VENV_DIR}"
fi

log "Installing Ansible in the project environment..."
"${ANSIBLE_BIN}/python" -m pip install --upgrade pip ansible

[[ -f "${REQUIREMENTS_FILE}" ]] || error "Ansible requirements file not found: ${REQUIREMENTS_FILE}"
log "Installing Ansible Galaxy dependencies from ${REQUIREMENTS_FILE}..."
ANSIBLE_COLLECTIONS_DIR="${PROJECT_DIR}/.ansible/collections"
"${ANSIBLE_BIN}/ansible-galaxy" collection install -r "${REQUIREMENTS_FILE}" \
    -p "${ANSIBLE_COLLECTIONS_DIR}"

success "Ansible installation completed."

# --------------------------------------------------
# 4. Verify installation
# --------------------------------------------------

log "Checking installed components..."

for binary in python3 sshpass; do
    command_exists "$binary" || error "$binary not found."
    printf "%-20s %s\n" "$binary" "$(command -v "$binary")"
done

for binary in ansible ansible-playbook ansible-galaxy; do
    [[ -x "${ANSIBLE_BIN}/${binary}" ]] || error "${binary} not found in ${VENV_DIR}."
    printf "%-20s %s\n" "$binary" "${ANSIBLE_BIN}/${binary}"
done

"${ANSIBLE_BIN}/ansible" --version | head -n 2
python3 --version

# --------------------------------------------------
# 5. SSH agent information
# --------------------------------------------------

log "Checking SSH configuration..."

if [[ -d "${HOME}/.ssh" ]]; then
    chmod 700 "${HOME}/.ssh"
fi

if command_exists ssh-add; then
    ssh-add -l || true
fi

# --------------------------------------------------
# 6. Final summary
# --------------------------------------------------

printf "\n"
printf "============================================\n"
printf "       ANSIBLE INSTALLATION COMPLETE\n"
printf "============================================\n"
printf "\n"

printf "Project directory: %s\n" "${PROJECT_DIR}"
printf "Ansible version:   %s\n" "$("${ANSIBLE_BIN}/ansible" --version | head -n 1)"
printf "\n"

printf "Next steps:\n"
printf "  cd %s\n" "${PROJECT_DIR}"
printf "  ANSIBLE_CONFIG=\"\$PWD/ansible.cfg\" .venv/bin/ansible nas -m ping\n"
printf "\n"

success "Ansible is ready. See README.md to configure the NAS."
