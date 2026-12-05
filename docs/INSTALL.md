# Installation sur une Fedora vierge

Ce guide explique comment provisionner une machine Fedora fraîchement installée.

## Prérequis

- Fedora Workstation installé
- Accès `sudo` sur la machine
- Connexion Internet
- Git installé

## Procédure complète

### 1. Cloner le dépôt

```bash
git clone git@github.com:domiq44/workstation-provisioning.git
cd workstation-provisioning
```

### 2. Installer les dépendances et initialiser Vault

```bash
./bootstrap.sh
```

Ce script installe `make`, `ansible` et `git` via `dnf`, puis crée le fichier `.vault/vault_pass.txt` (mot de passe Ansible Vault).

### 3. Configurer les variables

`bootstrap.sh` crée `group_vars/all.yml` depuis l'exemple. Éditez ce fichier selon vos besoins.

Variables à adapter a minima :

```yaml
git_user_name: "Votre Nom"
git_user_email: "vous@example.com"
git_github_user: "votre-compte-github"
```

Les flags `workstation_enable_*` sont à `true` par défaut pour une installation complète. Désactivez uniquement ce dont vous n'avez pas besoin :

```yaml
workstation_enable_docker: true
workstation_enable_virtualization: true
workstation_enable_vagrant: true
```

### 4. Valider d'abord sur une VM Vagrant (recommandé)

Si vous avez une VM Vagrant disponible :

```bash
./provision-workstation.sh --check --target vagrantvm --skip-tags git
```

### 5. Lancer le provisioning sur cette machine

> ⚠️ Cette étape cible **votre machine physique** (`localhost`). Une confirmation vous sera demandée avant exécution.

```bash
./provision-workstation.sh --target localhost
# ou
make run
```

## Première exécution

Lors du premier run, le rôle `git` générera une clé SSH dédiée à GitHub (`~/.ssh/id_github`) si elle n'existe pas déjà.

## Relancer le provisioning

Le provisioning est idempotent : il peut être relancé à volonté sans risque de duplication.

```bash
make run
```
