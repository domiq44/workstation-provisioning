# AGENTS.md

## Projet

`workstation-provisioning` — Provisioning automatisé et reproductible d'une workstation Fedora avec Ansible.

## Stack

- Ansible (playbooks + rôles YAML)
- Bash (scripts wrapper)
- Make (commandes pratiques)
- Markdown (documentation)

## Arborescence clé

```text
site.yml              # Playbook principal
bootstrap.sh          # Déps minimales (make, ansible, git) + init Vault
provision-workstation.sh  # Wrapper CLI (--check, --tags, --target, --verify...)
Makefile              # Commandes make (run, check, lint, idempotence, test, validate...)
roles/                # 5 rôles Ansible
  devtools/           # Dépôts RPM, éditeurs, Docker, C/C++, Rust, JetBrains
  git/                # Clé SSH GitHub, .ssh/config, .gitconfig, API GitHub
  virtualization/     # KVM/libvirt, libvirtd, groupes, polkit
  libvirt_config/     # Réseau libvirt, firewalld NAT, ip_forward, rp_filter
  user_environment/   # Bash, ~/bin, dotfiles, paquets, Vagrant
inventory/hosts       # Inventaire statique (localhost)
group_vars/all.yml.example  # Template variables (gitignoré)
tests/                # verify.yml, virtualization_test.yml
scripts/validate.sh   # Validation interne (handlers, syntaxe, fichiers)
docs/                 # 7 guides (ARCHITECTURE, CONFIGURATION, INSTALL, USAGE, TESTING, VAULT, LIBVIRT_DOCKER_NAT_FIX)
```

## Commandes principales

```bash
make run                 # Provisioning complet (défaut: localhost)
make check               # Mode --check (sans modification)
make dry                 # Simulation (--dry-run)
make lint                # ansible-playbook --syntax-check + ansible-lint
make validate            # scripts/validate.sh (handlers, syntaxe, fichiers de référence)
make verify              # tests/verify.yml (état post-provisioning)
make idempotence         # Double run, vérifie changed=0 au second run
make test-vagrant        # Test d'intégration Vagrant/libvirt (VM Alpine)
make arbo                # Génère l'arborescence du projet
```

Variables Makefile utiles : `TARGET` (localhost|vagrantvm), `TAGS`, `SKIP_TAGS`.

## Lancement

1. `./bootstrap.sh` — installe `make`, `ansible`, `git` via `dnf`, crée `.vault/vault_pass.txt`
2. `cp group_vars/all.yml.example group_vars/all.yml` puis éditer les variables
3. `make run` — une confirmation est demandée avant exécution sur `localhost`

## Sécurité

- Les secrets sont gérés par Ansible Vault (dossier `.vault/` gitignoré)
- `.vault/vault_pass.txt` est créé par `bootstrap.sh` avec `umask 077` et `chmod 600`
- Ne jamais committer de token ou de mot de passe en clair
- Le vrai secret GitHub vit dans `inventory/group_vars/vagrantvm/github.vault.yml` (chiffré)

## Conventions importantes

### Variables d'environnement

Utiliser `lookup('env', 'VAR')` pour accéder aux variables d'environnement (ex: `lookup('env', 'HOME')`, `lookup('env', 'USER')`). Ne pas utiliser `ansible_env.VAR` ni `ansible_facts['env']['VAR']` (dict access non supporté dans ce contexte).

### Conditions `when` sur variables optionnelles

Toujours utiliser `default(false)` : `workstation_enable_virtualization | default(false)`. Les variables de `group_vars/all.yml.example` ne sont pas chargées automatiquement sur CI.

### Mode check (`--check`)

- Sauter les tâches qui modifient le système de fichiers : `when: not ansible_check_mode`
- Sauter les tags qui dépendent de dépôts externes non disponibles en CI : `--skip-tags devtools`
- Installer `python3-libdnf5` pour que le module `dnf` fonctionne en check mode
- Créer le dossier `.vault` avant d'y écrire le fichier de mot de passe

### Paquets Fedora

- `python3-venv` n'existe pas comme paquet séparé (inclus dans `python3`)
- `nodejs` et `npm` ne sont pas dans l'image Fedora de base (installer via dnf)
- `python3-libdnf5` nécessaire pour le mode check du module `dnf`

## Rôles et tags

Chaque rôle expose des tags granulaires (ex: `devtools::docker`, `user_env::bash`, `git::ssh`, `virtualization::libvirtd`). Voir `docs/ARCHITECTURE.md` pour la liste complète et le tableau des rôles avec leurs conditions d'exécution.
