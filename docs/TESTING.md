# Tests, CI et idempotence

## Tests automatiques

### Test d'intégration Vagrant/libvirt

Lance une VM Fedora via Vagrant/libvirt, vérifie la connectivité SSH, puis détruit la VM.

```bash
make test-vagrant
```

Ce test nécessite Vagrant et libvirtd installés et fonctionnels sur l'hôte.

## CI GitHub Actions

Le workflow `.github/workflows/ci.yml` exécute 3 jobs :

1. **`lint-and-check`** :
   - `ansible-playbook site.yml --syntax-check`
   - vérification de `group_vars/all.yml.example`
   - `make validate` (cohérence interne : handlers, syntaxe, fichiers de référence)
   - `yamllint .` (validation YAML)
   - `shellcheck` sur les scripts shell
   - `markdownlint` sur les fichiers Markdown
2. **`check-mode`** : exécute le playbook en `--check` (sans modification) sur `localhost`, avec un Vault temporaire et le tag `git` sauté.
3. **`test-vagrant`** : test d'intégration Vagrant/libvirt. Fonctionnel sur les runners GitHub-hosted (Ubuntu) via le dépôt HashiCorp (`vagrant`), le plugin `vagrant-libvirt` et le groupe `libvirt` actif (`sg`). Reste `continue-on-error: true` car le KVM imbriqué n'est pas garanti : un flake éventuel ne bloque pas la CI.

## Vérification de l'état du poste

Après un provisioning, vérifiez que tout est correctement installé :

```bash
make verify
```

Exécute `tests/verify.yml` qui vérifie :

- Fichiers de configuration (`.bash_profile`, `~/bin`, `.vimrc`, `.ssh/config`, `.gitconfig`, `libvirt.conf`)
- Paquets installés (Docker — si `workstation_enable_docker` est vrai — et VSCode)
- Services actifs (libvirtd)
- Groupes (kvm, libvirt, docker)
- GitHub dans `known_hosts`
- `virsh uri` = `qemu:///system`
- `ip_forward` activé

```bash
make validate
```

Exécute `scripts/validate.sh` qui vérifie :

- la présence de `group_vars/all.yml.example`
- la syntaxe Ansible (`--syntax-check`)
- la cohérence des handlers (chaque `notify` a un handler correspondant)
- la présence des fichiers de référence (`ansible.cfg`, `requirements.yml`, `inventory/hosts`, `site.yml`)
- `ansible-lint` (si installé)

## Linting local

```bash
# YAML
yamllint .

# Scripts shell
shellcheck bootstrap.sh provision-workstation.sh scripts/validate.sh

# Markdown
markdownlint '**/*.md'

# Ansible
ansible-lint
```

## Idempotence

Le provisioning est conçu pour être relancé à volonté sans effet de bord. Une cible Makefile permet de le vérifier :

```bash
make idempotence TARGET=vagrantvm SKIP_TAGS=git
```

Cette cible exécute le playbook deux fois et vérifie que le second run ne produit aucun changement (`changed=0`) ni échec (`failed=0`).

## Reprise après échec

Si le playbook échoue à mi-parcours, relancer uniquement les rôles concernés :

```bash
# Relancer un rôle spécifique
./provision-workstation.sh --tags devtools --target localhost

# Relancer une sous-partie
./provision-workstation.sh --tags "libvirt_config::firewalld" --target localhost

# Vérifier l'état sans modifier (dry-run)
./provision-workstation.sh --check --target localhost
```

Les rôles sont conçus pour être idempotents : un relancement ne réapplique que ce qui manque.

Le fichier `.ansible-lint` configure les règles ignorées :

- `var-naming` : les variables de `defaults/main.yml` sont l'interface publique des rôles, destinées à être surchargées
- `command-instead-of-module` : `systemctl` utilisé dans `virtualization` (justifié)
- `comments-indentation` : indentation des commentaires dans les rôles
- `yaml` : règle `yaml` globale (conflits avec yamllint)

Lancer localement :

```bash
ansible-lint
```

## Évolutions récentes

### Remplacement de `command` par des modules natifs

- `systemctl list-unit-files` / `systemctl is-active` → `ansible.builtin.service_facts` + `ansible_facts.services` (`roles/virtualization/tasks/main.yml`)
- `getent group` → `lookup('ansible.builtin.getent', 'group')` (`roles/virtualization/tasks/main.yml`)
- `virsh net-info / net-list / net-define / net-start / net-autostart` → `community.libvirt.virt_net` (`roles/libvirt_config/tasks/network.yml`)

Les `command` restants n'ont pas d'équivalent module natif (`firewall-cmd --direct`, `vagrant plugin`, `ssh-keygen -R`, `ssh -T`, `git ls-remote`, `grep /proc/cpuinfo`) et sont documentés par commentaire inline dans le code.

### Réduction de `failed_when: false`

Les `failed_when: false` ont été remplacés par des conditions explicites (`*.failed`, `rc not in [0, 1]`) sur les tâches critiques de `libvirt_config`, `git`, `devtools` et `user_environment`.

### Pré-tâches et post-tâches globales (`site.yml`)

| Type | Tâche | Contrôle |
| ------ | ------- | ---------- |
| `pre_tasks` | `dnf update_cache` | `workstation_update_system` (défaut: false) |
| `pre_tasks` | `dnf update` (tous paquets) | `workstation_update_system` (défaut: false) |
| `post_tasks` | Résumé `debug` | Toujours |
| `post_tasks` | Webhook notification | `provision_notify_webhook` si définie |

Les `pre_tasks` de mise à jour système sont désactivées par défaut (non idempotent, peut être long). La variable `workstation_update_system` est définie dans `group_vars/all.yml.example`.

### Notification de fin de provisioning

À la fin de chaque run, un résumé s'affiche via `debug`. Une notification HTTP (webhook Slack, Discord, ou tout endpoint récepteur) peut être envoyée en renseignant `provision_notify_webhook` dans `group_vars/all.yml` :

```yaml
provision_notify_webhook: "https://hooks.slack.com/services/..."
```

Une requête POST JSON est alors envoyée avec le nom de l'hôte et le statut.
