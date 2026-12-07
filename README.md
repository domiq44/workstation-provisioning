# 🚀 workstation-provisioning

Provisioning automatisé et reproductible d'une workstation Fedora avec Ansible.

<p align="center">
  <img src="https://img.shields.io/badge/Ansible-Automation-blue?logo=ansible" />
  <img src="https://img.shields.io/badge/Fedora-Workstation-294172?logo=fedora&logoColor=white" />
  <img src="https://img.shields.io/badge/Idempotent-Yes-success" />
  <img src="https://img.shields.io/badge/License-MIT-green" />
</p>

## 🎯 Objectif

Obtenir une machine Fedora prête à travailler en quelques minutes, sans configuration manuelle, reproductible sur n'importe quel poste.

## 📦 Fonctionnalités principales

- **Outils de développement** : VSCode (Insiders optionnel), JetBrains Toolbox, toolchains C/C++, Rust
- **Environnement Git & SSH** : clé dédiée par machine, intégration API GitHub
- **Conteneurs** : Docker (moby-engine + plugin compose)
- **Virtualisation** : KVM, libvirt, polkit, Vagrant
- **Réseau** : correction firewalld/libvirt/Docker pour l'Internet dans les VMs
- **Applications** : Flatpaks (Flathub) et AppImages
- **Dotfiles et scripts** : shell personnalisé, utilitaires, pages man

## 📚 Documentation

| Document | Contenu |
| :--- | :--- |
| [`INSTALL.md`](docs/INSTALL.md) | Installation sur une Fedora vierge, prérequis, procédure complète |
| [`USAGE.md`](docs/USAGE.md) | Quick Start, commandes Makefile, scénarios d'usage |
| [`CONFIGURATION.md`](docs/CONFIGURATION.md) | Variables configurables, flags, Git/GitHub, paquets supplémentaires |
| [`VAULT.md`](docs/VAULT.md) | Gestion du mot de passe Ansible Vault |
| [`ARCHITECTURE.md`](docs/ARCHITECTURE.md) | Pipeline, rôles, tags, détails techniques |
| [`TESTING.md`](docs/TESTING.md) | Tests automatiques, CI, idempotence |
| [`LIBVIRT_DOCKER_NAT_FIX.md`](docs/LIBVIRT_DOCKER_NAT_FIX.md) | Correction NAT libvirt/Docker (firewalld, rp_filter) |

## 🏗️ Architecture

```text
bootstrap.sh
    ↓
provision-workstation.sh
    ↓
ansible-playbook site.yml
    ↓
roles/ (user_environment, devtools, git, virtualization, libvirt_config)
```

## 🔐 Sécurité

- Testez d'abord sur une VM Vagrant (`--target vagrantvm`) avant de lancer sur votre machine physique (`localhost`).
- Une confirmation explicite est demandée avant toute exécution sur `localhost`.
- Les secrets sont gérés via Ansible Vault (voir [`VAULT.md`](docs/VAULT.md)).
- La vérification des clés hôtes SSH est activée (`host_key_checking = True`). Les connexions vers la VM Vagrant restent possibles car le wrapper génère un inventaire avec `StrictHostKeyChecking=no`.

## 📜 Licence

MIT — libre, ouvert, modifiable.

## 🪝 Qualité du code et Pre-push hook

Un hook `pre-push` est fourni dans `scripts/hooks/pre-push` pour bloquer tout push si le code Ansible n'est pas valide.

### Installation (à faire sur chaque clone)

Le hook n'est pas versionné dans `.git/hooks/` (Git ne le permet pas). Installez-le manuellement :

```bash
ln -sf ../../scripts/hooks/pre-push .git/hooks/pre-push
chmod +x .git/hooks/pre-push
```

### Vérifications effectuées avant chaque push

| # | Vérification | Outil | Bloque le push |
| --- | --- | --- | --- |
| 1 | Syntaxe Ansible | `ansible-playbook site.yml --syntax-check` | Oui |
| 2 | Lint Ansible | `ansible-lint` | Oui |
| 3 | Lint YAML | `yamllint .` | Oui |
| 4 | Espacements | `git diff --check --cached` | Oui |
| 5 | Secrets en dur | Détection motifs (`api_key`, `password`, `token`…) | Non (avertissement) |
| 6 | Grille complète | `make validate` | Oui |

En cas d'échec, le push est interrompu et le message d'erreur s'affiche. Vous pouvez outrepasser le hook (déconseillé) avec `git push --no-verify`.

> **Note :** Les hooks côté client ne remplacent pas la CI GitHub Actions, qui s'exécute sur chaque push avec l'environnement complet (Fedora 41, ansible-lint, yamllint, shellcheck, markdownlint).
