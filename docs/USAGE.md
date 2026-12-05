# Quick Start et utilisation

## 🚀 Quick Start

> **Sécurité** : par défaut, testez d'abord sur la VM Vagrant (`--target vagrantvm`).
> Ne passez sur `localhost` que lorsque vous êtes confiant, car c'est votre machine physique.

### 1. Démarrer la VM Vagrant (préalable)

Le provisioning cible une VM Vagrant fournie par le projet externe
[`vagrant-libvirt-fedora`](https://github.com/domiq44/vagrant-libvirt-fedora).
Clonez-le et démarrez la VM via sa cible Make (validation du Vagrantfile,
logs horodatés, provisioning activé) :

```bash
git clone https://github.com/domiq44/vagrant-libvirt-fedora.git
cd vagrant-libvirt-fedora && make up-full
```

- `make up-full` : démarre la VM avec son provisioning (recommandé, c'est
  l'entrée documentée du projet).
- `make up` : démarre la VM sans provisioning (si vous voulez la provisionner
  uniquement avec ce dépôt Ansible).
- `./scripts/vagrant-up.sh` : script sous-jacent utilisé par les deux cibles.

Le wrapper `provision-workstation.sh` détecte automatiquement la VM via
`vagrant ssh-config`. Si le dépôt est cloné ailleurs que dans
`$HOME/linux_setup/linux_fedora/vagrant-libvirt-fedora`, surchargez le chemin
via la variable `VAGRANT_DIR` (voir plus bas).

### 2. Installer les dépendances et initialiser Vault

```bash
./bootstrap.sh
```

### 3. Configurer les variables (obligatoire)

`bootstrap.sh` crée `group_vars/all.yml` depuis l'exemple. Éditez ce fichier selon vos besoins.

### 4. Valider sans modifier (mode check sur la VM)

```bash
./provision-workstation.sh --check --target vagrantvm --skip-tags git
```

### 5. Lancer le provisioning sur la VM

```bash
./provision-workstation.sh --target vagrantvm --skip-tags git
```

### 6. (Après validation) Lancer en local

```bash
./provision-workstation.sh --target localhost
# ou
make run
```

## 🛠️ Commandes Makefile

| Commande | Description |
| :--- | :--- |
| `make run` | Provisioning complet |
| `make check` | Mode `--check` (sans modification) |
| `make dry` | Simulation (`--dry-run`) |
| `make tags TAGS=x` | Exécute uniquement certains tags |
| `make list-tags` | Affiche les tags disponibles |
| `make galaxy-install` | Installe les collections Galaxy |
| `make lint` | Vérifie la syntaxe Ansible (`--syntax-check` + `ansible-lint` si disponible) |
| `make validate` | Validation interne (handlers, syntaxe, fichiers de référence) |
| `make verify` | Vérifie l'état du poste après provisioning (`tests/verify.yml`) |
| `make libvirt-fix` | Applique uniquement la recette libvirt/firewalld |
| `make idempotence` | Double run, vérifie `changed=0` au second run |
| `make test-vagrant` | Test d'intégration Vagrant/libvirt |
| `make test` | Lance tous les tests |
| `make arbo` | Génère l'arborescence du projet |

## ↩️ Rollback libvirt_config

Le script `scripts/rollback-libvirt-config.sh` défait les modifications du rôle
`libvirt_config` (firewalld, sysctl, réseau libvirt default, `~/.config/libvirt`,
plugins Vagrant). Utile pour remettre le poste dans l'état initial après un test.

```bash
./scripts/rollback-libvirt-config.sh
```

> **Attention** : si vous utilisez vagrant-libvirt au quotidien, le rollback casse
> ce setup. Relancez ensuite `make run TARGET=localhost TAGS="virtualization::libvirt_config"`
> pour restaurer la configuration.

### Variables Makefile

| Variable | Description | Défaut |
| :--- | :--- | :--- |
| `TARGET` | Cible (`localhost`, `vagrantvm`) | `localhost` |
| `TAGS` | Tags à exécuter uniquement | — |
| `SKIP_TAGS` | Tags à exclure | — |

### Exemples

```bash
make run TARGET=vagrantvm
make check TARGET=vagrantvm SKIP_TAGS=git
make tags TAGS=git TARGET=vagrantvm
make libvirt-fix TARGET=vagrantvm
make idempotence TARGET=vagrantvm SKIP_TAGS=git
```

## 📚 Scénarios d'usage

| Scénario | Commande | Résultat |
| :--- | :--- | :--- |
| Nouvelle machine | `make run` | Installation complète |
| Machine existante | `make run` | Mise en conformité |
| Fix réseau libvirt/Docker | `make libvirt-fix` | Réseau VM réparé |
| Virtualisation complète | `make tags TAGS=virtualization` | Stack restaurée |
| Rôle Git uniquement | `make tags TAGS=git` | Configuration Git/SSH |

## Cible Vagrant

Le script détecte automatiquement la VM via `vagrant ssh-config`.

### Chemin de la VM

Par défaut : `$HOME/linux_setup/linux_fedora/vagrant-libvirt-fedora`

Surcharge possible :

```bash
export VAGRANT_DIR="/chemin/vers/ta/vm/vagrant"
```

### Workflow cible Vagrant

```bash
# 1. Démarrer la VM
cd $VAGRANT_DIR && vagrant up

# 2. Provisionner la VM
./provision-workstation.sh --target vagrantvm

# 3. Vérification post-provisioning
./provision-workstation.sh --verify --target vagrantvm
```

## 🔐 Mot de passe demandé par Ansible

Lors de l'exécution, Ansible peut vous demander un mot de passe via `BECOME password:`.

Il s'agit de **votre mot de passe utilisateur** (pour `sudo` / `become`), **pas** du mot de passe Ansible Vault.

Le mot de passe Vault est déjà fourni automatiquement via l'option `--vault-password-file`.

Cet avertissement s'affiche aussi à l'écran avant l'exécution, pour les cibles `localhost` et `vagrantvm`.

## 📢 Notification de fin de provisioning

À la fin de chaque run, un résumé s'affiche via `debug`. Vous pouvez également envoyer une notification HTTP (webhook Slack, Discord, ou tout endpoint récepteur) en renseignant `provision_notify_webhook` dans `group_vars/all.yml` :

```yaml
provision_notify_webhook: "https://hooks.slack.com/services/..."
```

Une requête POST JSON est alors envoyée avec le nom de l'hôte et le statut.

## 🔄 Mise à jour système avant provisioning (optionnel)

Par défaut, aucun `dnf update` n'est exécuté avant les rôles (non idempotent, peut être long). Pour l'activer :

```yaml
workstation_update_system: true
```

Deux `pre_tasks` sont alors lancées avant les rôles :

- `dnf update_cache` (rafraîchir les dépôts)
- `dnf update` (mettre à jour tous les paquets à leur dernière version)
