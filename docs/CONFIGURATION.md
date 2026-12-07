# Variables configurables

Toutes les variables sont surchargeables dans `group_vars/all.yml`.

## Première utilisation

```bash
cp group_vars/all.yml.example group_vars/all.yml
# Éditez group_vars/all.yml selon vos besoins
```

Le fichier `group_vars/all.yml` est **gitignoré** : il ne doit pas être versionné.
Le fichier `group_vars/all.yml.example` sert de référence versionnée.

## Activation des fonctionnalités

Dans `group_vars/all.yml.example`, tous les flags sont à `true` pour une installation
complète (c'est ce fichier que `bootstrap.sh` copie). Désactivez uniquement ce dont
vous n'avez pas besoin. À défaut de définition, le code retombe sur `false`
(`default(false)`) : une variable absente désactive la fonctionnalité.

```yaml
workstation_enable_docker: true
workstation_enable_virtualization: true
workstation_enable_vagrant: true
```

> **Note** : `workstation_enable_virtualization` contrôle l'installation et la configuration de **KVM/libvirt** (hyperviseur). `workstation_enable_vagrant` contrôle l'installation de l'outil **Vagrant** (gestionnaire de VMs). Ces deux flags sont indépendants : vous pouvez installer Vagrant sans KVM (ex. avec VirtualBox) ou configurer libvirt sans Vagrant.

## Paquets de développement supplémentaires

```yaml
workstation_extra_dev_packages:
  - htop
  - ncdu
  - strace
  - tcpdump
  - python3-pip
```

Ces paquets sont installés par le rôle `devtools`.

### Exemple : outils de diagnostic réseau

```yaml
workstation_extra_dev_packages:
  - tcpdump
  - wireshark-cli
  - mtr
  - nmap
```

Puis relancer :

```bash
./provision-workstation.sh --tags devtools --target vagrantvm
```

## Variables Git & GitHub

Le rôle `git` gère l'environnement Git, SSH et l'intégration GitHub.

### Valeurs par défaut

```yaml
git_user_name: "Votre Nom"
git_user_email: "vous@example.com"
git_github_user: "votre-compte-github"

git_ssh_key_path: "{{ lookup('env', 'HOME') }}/.ssh/id_github"
git_github_key_name_prefix: "fedora-"
github_token: ""
```

### Comment les surcharger

```yaml
git_user_name: "Votre Nom"
git_user_email: "vous@example.com"
git_github_user: "votre-compte-github"
github_token: "ghp_xxxxxxxxxxxxxxxxxxxxx"
```

- `github_token` : token GitHub optionnel. Si vide, les appels API GitHub sont désactivés.
- Une clé SSH dédiée (`~/.ssh/id_github`) est générée automatiquement si absente.

## AppImages et Flatpaks (rôle `user_environment`)

### Flatpaks

```yaml
flatpak_apps:
  - org.cockpit_project.CockpitClient
  - io.podman_desktop.PodmanDesktop
```

Chaque entrée est un identifiant d'application Flathub. L'installation est
idempotente (module `community.general.flatpak`) : les applications déjà
présentes ne sont pas réinstallées.

> **Convention** : ne lister ici **que** les applications qui ne sont **pas**
> installables via GNOME Logiciel (absentes des remotes `fedora`/`flathub` et
> sans RPM). Les applications disponibles dans GNOME Logiciel s'installent
> manuellement depuis l'interface, pas via ce rôle.

Pour vérifier qu'une application est absente de GNOME Logiciel :

```bash
flatpak remote-info fedora <app.id>   # version officielle Fedora ?
flatpak remote-info flathub <app.id>  # présente dans flathub ?
dnf info <nom_rpm>                    # équivalent RPM ?
```

### AppImages

```yaml
appimage_apps:
  - name: ancestris
    url: https://www.ancestris.org/dl/pub/ancestris/releases/Ancestris13.AppImage
    dest: "{{ lookup('env', 'HOME') }}/bin/ancestris"
    desktop_name: Ancestris
    categories: "Office;Genealogy;"
    icon: ancestris
    checksum: "sha256:0123456789abcdef..."
```

Le champ `checksum` est **optionnel**. Renseigné, il permet à `get_url` de
vérifier l'intégrité du téléchargement (format `sha256:<hex>`,
`sha512:<hex>`, etc.). Oublié, le téléchargement reste inchangé.

Après création des fichiers `.desktop`, le rôle affiche un message
informatif : le menu du bureau (Cinnamon, GNOME, KDE, etc.) peut nécessiter
un redémarrage de session pour afficher les nouvelles AppImages. Un
`killall -HUP <shell>` (cinnamon, gnome-shell, xfce4-panel, mate-panel)
est suggéré mais pas exécuté automatiquement (pour ne pas perturber la
session en cours).

## VSCode (rôle `devtools`)

```yaml
# Extensions VSCode installées via `code --install-extension`
vscode_extensions:
  - redhat.ansible
  - redhat.vscode-yaml
  - mads-hartmann.bash-ide-vscode
  - ms-vscode.makefile-tools
  - DavidAnson.vscode-markdownlint
  - ms-azuretools.vscode-docker
  - eamodio.gitlens
  - ms-python.python
  - ms-vscode.cpptools
  - rust-lang.rust-analyzer
  - bbenoist.Vagrant
  - kilocode.kilo-code

# Désactiver télémétrie VSCode (settings.json)
vscode_settings:
  telemetry.telemetryLevel: "off"
  telemetry.enableCrashReporter: false
  telemetry.enableTelemetry: false

# Installer VSCode Insiders en plus de VSCode stable
install_vscode_insiders: false
```

## Paquets système (rôle `devtools`)

```yaml
# Paquets Docker (moby-engine + plugin compose)
docker_packages:
  - moby-engine
  - docker-compose

# Paquets Podman (variable définie mais non utilisée par les tâches actuelles)
podman_packages:
  - podman
  - podman-compose

# Toolchain C/C++
c_cpp_packages:
  - clang-tools-extra
  - cmake
  - cppcheck
  - gcc
  - gdb
  - libasan
  - libubsan
  - meson
  - ncurses
  - ncurses-devel
  - ninja-build
  - pcre2
  - pcre2-devel
  - valgrind

# Toolchain Rust
rust_packages:
  - cargo
  - rust
  - rust-src
  - ripgrep

# Groupes de paquets activés (c_cpp, rust)
package_groups:
  - name: c_cpp
    enabled: true
    packages: "{{ c_cpp_packages }}"
  - name: rust
    enabled: true
    packages: "{{ rust_packages }}"
```

## JetBrains Toolbox (rôle `devtools`)

```yaml
jetbrains_version: "2.3.2.31487"
jetbrains_url: "https://download.jetbrains.com/toolbox/jetbrains-toolbox-{{ jetbrains_version }}.tar.gz"
jetbrains_checksum_url: "https://download.jetbrains.com/toolbox/jetbrains-toolbox-{{ jetbrains_version }}.tar.gz.sha256"
jetbrains_install_dir: "/opt/jetbrains-toolbox"
jetbrains_symlink: "/usr/local/bin/jetbrains-toolbox"
```

## Environnement utilisateur (rôle `user_environment`)

```yaml
# Scripts installés dans /etc/profile.d
profile_scripts:
  - custom-prompt.sh
  - custom-aliases.sh
  - vagrant-cert.sh

# Scripts installés dans ~/bin
bin_scripts:
  - backup-clion.sh
  - backup-idea.sh
  - borg-diskforge
  - borg-homeshield
  - borg-restore
  - c
  - vagrant-clean.sh
  - what-depends

# Pages man utilisateur
manpages:
  - borg-diskforge.1
  - borg-homeshield.1

# Paquets système (liste longue : outils CLI, utilitaires, etc.)
user_env_packages:
  - bleachbit
  - borgbackup
  - btop
  # ... (voir roles/user_environment/defaults/main.yml pour la liste complète)
```

## Virtualisation (rôle `virtualization`)

Variables surchargeables dans `group_vars/all.yml` :

```yaml
# Utilisateur ajouté aux groupes kvm et libvirt
virtualization_user: "{{ lookup('env', 'USER') }}"

# Paquets de virtualisation installés
virtualization_packages:
  - "@virtualization"
  - virt-manager
  - bridge-utils
```

## Dépôt de test GitHub (optionnel)

```yaml
git_test_repo: "votre-compte/dotfiles.git"
```

Si renseigné, un test de lecture (`git ls-remote`) est effectué sur ce dépôt.

## Mise à jour du système (optionnel)

Une variable permet d'exécuter un `dnf update` avant l'installation des rôles :

```yaml
# Déconseillé en production : non idempotent et peut être long.
workstation_update_system: false
```

Désactivée par défaut.

## Notification de fin de provisioning

Une variable optionnelle permet d'envoyer une notification HTTP à la fin du provisioning :

```yaml
# URL de webhook (Slack, Discord, ou tout endpoint HTTP récepteur)
provision_notify_webhook: ""
```

Si renseigné, une requête POST JSON est envoyée à cette URL avec le statut et le nom de l'hôte. Si vide (défaut), seul un message `debug` s'affiche à l'écran.
