# ARCHITECTURE.md

Pipeline et détails techniques

## Pipeline d'exécution

```text
bootstrap.sh
    ↓
provision-workstation.sh
    ↓
ansible-playbook site.yml
    ↓
roles/
```

### `bootstrap.sh`

- Vérifie la présence de `dnf` (sécurité Fedora)
- Installe les dépendances minimales : `make`, `ansible`, `git`
- Crée le dossier `.vault/` et le fichier `vault_pass.txt` (mot de passe Vault)

### `provision-workstation.sh`

Wrapper autour d'`ansible-playbook` avec les fonctionnalités suivantes :

- Logs horodatés vers `stdout` et fichier dans `logs/`
- `ANSIBLE_FORCE_COLOR=1` pour les couleurs à l'écran
- Auto-détection d'une VM Vagrant via `vagrant ssh-config` (quand `--target vagrantvm`)
- Vérification que la VM est démarrée (`running`)
- Confirmation explicite avant exécution sur `localhost`
- Options : `--check`, `--tags`, `--skip-tags`, `--dry-run`, `--target`, `--list-hosts`, `--list-tags`

### `site.yml`

Playbook principal qui orchestre les rôles avec conditions et tags.

| Rôle | Tags | Condition |
| :--- | :--- | :--- |
| `user_environment` | `user_env`, `user_env::*` | Toujours |
| `devtools` | `devtools`, `devtools::*` | Toujours |
| `git` | `git`, `git::ssh`, `git::config`, `git::github_api` | Toujours |
| `virtualization` | `virtualization`, `virtualization::*` | `workstation_enable_virtualization` |
| `libvirt_config` | `virtualization`, `libvirt_fix` | `workstation_enable_virtualization` + hôte (pas guest) |

## Rôles

### `user_environment`

Dotfiles, scripts dans `~/bin`, pages man, `.vimrc`, paquets système, Vagrant + plugin libvirt.

### `devtools`

Dépôts RPM (Microsoft VSCode), éditeurs de code, Docker, toolchain C/C++, Rust, JetBrains Toolbox, paquets supplémentaires.

### `git`

Clé SSH dédiée GitHub (une clé par machine, idempotente), intégration API GitHub, `.ssh/config`, `.gitconfig`, `.gitignore_global`. Tâches découpées en `ssh.yml`, `github_api.yml`, `config.yml`.

### `virtualization`

libvirt, qemu, virt-manager, bridge-utils, activation de `libvirtd`, groupes `kvm` et `libvirt`, polkit.

### `libvirt_config`

Configuration réseau : firewalld (masquerade, forward, source), règles FORWARD directes, `ip_forward`, `rp_filter`, plugins Vagrant (`vagrant-libvirt`, `vagrant-mutate`). Tâches découpées en `network.yml`, `firewall.yml`, `sysctl.yml`, `vagrant.yml`. Exécuté uniquement sur l'hôte (pas sur une VM invitée).

## Tags

Les rôles utilisent des tags granulaires pour permettre l'exécution partielle :

- `git`, `git::ssh`, `git::config`, `git::github_api`
- `devtools`, `devtools::repos`, `devtools::editors`, `devtools::packages`, `devtools::docker`, `devtools::vscode`, `devtools::jetbrains`, `devtools::extra_packages`
- `user_env`, `user_env::bash`, `user_env::binfiles`, `user_env::dotfiles`, `user_env::packages`, `user_env::vagrant`
- `virtualization`, `virtualization::packages`, `virtualization::libvirtd`, `virtualization::groups`, `virtualization::polkit`, `virtualization::libvirt_config`
- `libvirt_fix`

## Limitations connues

- **Fedora uniquement** : le projet est verrouillé à Fedora (module `dnf`, `yum_repository`, scripts dnf). Aucun support multi-distribution (Debian/Ubuntu, Arch, RHEL). Justifié pour une workstation personnelle, mais limite la réutilisabilité.
- **`command` sans équivalent module natif** : certaines tâches utilisent `ansible.builtin.command` pour des opérations qui n'ont pas de module Ansible natif : `firewall-cmd --direct`, `vagrant plugin list/install`, `ssh-keygen -R`, `ssh -T`, `git ls-remote`, `grep /proc/cpuinfo`. Elles sont documentées par un commentaire inline dans le code source et utilisent des `failed_when` explicites pour éviter de masquer les échecs silencieux.
- **Pas de tests unitaires Molecule** : seuls des tests d'intégration existent (`tests/verify.yml`, `tests/virtualization_test.yml`).
- **Pas de provisioning réel sur localhost en CI** : le job `check-mode` ne fait que `--check` ; le test d'intégration tourne sur Ubuntu, pas sur Fedora cible.

## Conventions de codage

- `lookup('env', 'HOME')` / `lookup('env', 'USER')` pour accéder aux variables d'environnement (pas `ansible_env.VAR`)
- `default(false)` sur les variables optionnelles (ex: `workstation_enable_virtualization | default(false)`)
- `no_log: true` sur les tâches manipulant des tokens/secrets
- `backup: true` sur les templates de configuration (`.ssh/config`, `.gitconfig`, `settings.json`)
- `set -euo pipefail` dans tous les scripts Bash
- Templates Jinja2 isolés dans `roles/*/templates/`
- Préfixe de rôle dans les tags (ex: `devtools::docker`, `user_env::bash`, `git::ssh`)
