# Ansible_HomeNAS

Ansible configuration for my home NAS (`usgos_pro`).

## Layout

```
ansible.cfg              Ansible configuration (inventory, roles, collections, logging)
requirements.yml         Ansible Galaxy collections (same set as the steam-os repository)
macos_install.sh         Installs Homebrew, Python and Ansible (venv) plus the collections on a Mac
linux_install.sh         Installs Python, sshpass and Ansible (venv) plus the collections on Linux (apt, dnf, pacman, zypper)
inventory/
  hosts.yml              Managed hosts: the NAS (`usgos_pro`, group `nas`)
  group_vars/nas/        Variables for the NAS; secrets go encrypted with ansible-vault
playbooks/
  ping.yml               Connectivity test
  init_config.yml        Full NAS configuration
roles/
  ssh_config/            Deploys the SSH public key for the connection user
  ansible_controller/    Installs ansible and its dependencies so the NAS can run the steam-os playbooks
  ansible_repo/          Clones the Ansible_SteamOS repository from GitHub over SSH
```

## Usage

```bash
./macos_install.sh   # macOS
./linux_install.sh   # Linux
ANSIBLE_CONFIG="$PWD/ansible.cfg" .venv/bin/ansible-playbook playbooks/init_config.yml
```

`group_vars` must live next to the inventory (`inventory/group_vars/`) for `ansible-playbook` to load them.

## Secrets

Sensitive values are encrypted with `ansible-vault` variable by variable. The vault password lives in `.vaultkey` (git-ignored, copy it from the steam-os repository). To encrypt a new value:

```bash
.venv/bin/ansible-vault encrypt_string --name variable_name 'value'
```

Connecting with a password needs `sshpass` on the Mac; once the key is deployed, key authentication is used.
