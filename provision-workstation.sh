#!/usr/bin/env bash

# ------------------------------------------------------------
# Configuration
# ------------------------------------------------------------
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "$0")" && pwd)"
LOGDIR="$PROJECT_ROOT/logs"
VAULT_DIR="$PROJECT_ROOT/.vault"
VAULT_PASS_FILE="$VAULT_DIR/vault_pass.txt"
LOGFILE="$LOGDIR/provision-workstation_$(date +'%Y-%m-%d_%H-%M-%S').log"
TARGET="localhost"

# Dossier où se trouve ta VM Vagrant (surchargeable via variable d'environnement VAGRANT_DIR)
VAGRANT_DIR="${VAGRANT_DIR:-$HOME/linux_setup/linux_fedora/vagrant-libvirt-fedora}"

mkdir -p "$LOGDIR" "$VAULT_DIR"

# ------------------------------------------------------------
# Créer group_vars/all.yml depuis l'exemple si absent
# ------------------------------------------------------------
GROUP_VARS_FILE="$PROJECT_ROOT/group_vars/all.yml"
GROUP_VARS_EXAMPLE="$PROJECT_ROOT/group_vars/all.yml.example"

if [ ! -f "$GROUP_VARS_FILE" ] && [ -f "$GROUP_VARS_EXAMPLE" ]; then
    echo "[provision-workstation] Création de $GROUP_VARS_FILE depuis l'exemple"
    cp "$GROUP_VARS_EXAMPLE" "$GROUP_VARS_FILE"
    echo "[provision-workstation] ✔ Fichier $GROUP_VARS_FILE créé (à adapter selon vos besoins)"
elif [ -f "$GROUP_VARS_FILE" ]; then
    echo "[provision-workstation] ✔ Fichier $GROUP_VARS_FILE déjà présent"
fi

export ANSIBLE_FORCE_COLOR=1

# ------------------------------------------------------------
# Fonction de log
# ------------------------------------------------------------
log() {
    echo "[$(date +'%Y-%m-%d %H:%M:%S')] $*" | tee -a "$LOGFILE"
}

# ------------------------------------------------------------
# Options CLI
# ------------------------------------------------------------
CHECK_MODE=0
DRY_RUN=0
TAGS=""
SKIP_TAGS=""
LIST_HOSTS=0
VERIFY=0
LIST_TAGS=0

usage() {
    echo "Usage: $0 [options]"
    echo ""
    echo "Options :"
    echo "  --check              Exécute Ansible en mode check"
    echo "  --verify             Lance la vérification post-provisioning"
    echo "  --tags tag1,tag2     Exécute uniquement certains tags"
    echo "  --skip-tags tag1,tag2 Exclut certains tags"
    echo "  --dry-run            Affiche la commande sans l'exécuter"
    echo "  --target <hôte>      Cible spécifique (localhost, vagrantvm)"
    echo "  --list-hosts         Affiche les hôtes ciblés"
    echo "  --list-tags          Affiche les tags disponibles"
    echo "  -h, --help           Affiche cette aide"
    exit 0
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --verify) VERIFY=1; shift ;;
        --tags) [[ $# -lt 2 ]] && { echo "Erreur: --tags nécessite un argument"; exit 1; }
                TAGS="$2"; shift 2 ;;
        --skip-tags) [[ $# -lt 2 ]] && { echo "Erreur: --skip-tags nécessite un argument"; exit 1; }
                SKIP_TAGS="$2"; shift 2 ;;
        --check) CHECK_MODE=1; shift ;;
        --dry-run) DRY_RUN=1; shift ;;
        --target) [[ $# -lt 2 ]] && { echo "Erreur: --target nécessite un argument"; exit 1; }
                  TARGET="$2"; shift 2 ;;
        --list-hosts) LIST_HOSTS=1; shift ;;
        --list-tags) LIST_TAGS=1; shift ;;
        -h|--help) usage ;;
        *) echo "Option inconnue : $1"; usage ;;
    esac
done

log "===== Début du provisioning de la workstation ====="
log "Options : check=$CHECK_MODE, verify=$VERIFY, tags='$TAGS', skip-tags='$SKIP_TAGS', dry-run=$DRY_RUN, target=$TARGET"

# ------------------------------------------------------------
# Vérification du fichier Vault
# ------------------------------------------------------------
if [[ ! -f "$VAULT_PASS_FILE" ]]; then
    log "ERREUR : fichier Vault manquant : $VAULT_PASS_FILE"
    exit 1
fi

# ------------------------------------------------------------
# Vérification d'Ansible
# ------------------------------------------------------------
if ! command -v ansible-playbook >/dev/null 2>&1; then
    log "Ansible non installé. Installation via dnf..."
    sudo dnf install -y ansible 2>&1 | tee -a "$LOGFILE"
else
    log "Ansible déjà installé."
fi

# ------------------------------------------------------------
# Auto-détection Vagrant
# ------------------------------------------------------------
TEMP_INVENTORY="$(mktemp /tmp/vagrant_inventory_XXXX.yml)"

if [[ "$TARGET" == "vagrantvm" ]]; then
    if [[ ! -d "$VAGRANT_DIR/.vagrant" ]]; then
        log "ERREUR : Aucun environnement Vagrant trouvé dans $VAGRANT_DIR"
        log "  Initialise la VM avec : cd $VAGRANT_DIR && vagrant up"
        exit 1
    fi

    VM_STATE=$(cd "$VAGRANT_DIR" && vagrant status --machine-readable 2>/dev/null | awk -F, '/state,/ {print $4; exit}')
    if [[ "$VM_STATE" != "running" ]]; then
        log "ERREUR : La VM Vagrant n'est pas démarrée (état : ${VM_STATE:-inconnu})"
        log "  Démarre-la avec : cd $VAGRANT_DIR && vagrant up"
        exit 1
    fi

    log "Détection automatique de la VM Vagrant..."

    SSH_CONFIG=$(cd "$VAGRANT_DIR" && vagrant ssh-config)

    HOST=$(echo "$SSH_CONFIG" | awk '/HostName/ {print $2}')
    USER=$(echo "$SSH_CONFIG" | awk '/User / {print $2}')
    PORT=$(echo "$SSH_CONFIG" | awk '/Port/ {print $2}')
    KEY=$(echo "$SSH_CONFIG" | awk '/IdentityFile/ {print $2}')

    log "Vagrant détecté :"
    log "  Host = $HOST"
    log "  User = $USER"
    log "  Port = $PORT"
    log "  Key  = $KEY"

    cat > "$TEMP_INVENTORY" <<EOF
all:
  hosts:
    vagrantvm:
      ansible_host: "$HOST"
      ansible_user: "$USER"
      ansible_port: $PORT
      ansible_ssh_private_key_file: "$KEY"
      ansible_ssh_common_args: "-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null"
EOF

    INVENTORY_FILE="$TEMP_INVENTORY"
    EXTRA_VARS="vagrant_ip=$HOST"
else
    INVENTORY_FILE="$PROJECT_ROOT/inventory/hosts"
    EXTRA_VARS=""
fi

# ------------------------------------------------------------
# Mode dry-run
# ------------------------------------------------------------
if [[ "$DRY_RUN" -eq 1 ]]; then
    log "[DRY-RUN] Aucun changement ne sera effectué."
    exit 0
fi

# ------------------------------------------------------------
# Commandes spéciales
# ------------------------------------------------------------
if [[ "$LIST_HOSTS" -eq 1 ]]; then
    cd "$PROJECT_ROOT"
    ansible-playbook site.yml -i "$INVENTORY_FILE" -l "$TARGET" --list-hosts --vault-password-file "$VAULT_PASS_FILE"
    exit 0
fi

if [[ "$LIST_TAGS" -eq 1 ]]; then
    cd "$PROJECT_ROOT"
    ansible-playbook site.yml -i "$INVENTORY_FILE" -l "$TARGET" --list-tags --vault-password-file "$VAULT_PASS_FILE"
    exit 0
fi

# ------------------------------------------------------------
# IMPORTANT : se placer dans le dossier du projet
# ------------------------------------------------------------
cd "$PROJECT_ROOT"

# ------------------------------------------------------------
# Confirmation avant exécution sur localhost (machine physique)
# ------------------------------------------------------------
if [[ "$TARGET" == "localhost" ]]; then
    echo ""
    echo "================================================================"
    echo "  ATTENTION : Vous ciblez localhost (votre machine physique)."
    echo "  Toutes les modifications seront appliquées directement."
    echo "  Vérifiez d'abord sur la VM Vagrant (--target vagrantvm)."
    echo "================================================================"
    echo ""
    read -p "Êtes-vous sûr de vouloir exécuter sur localhost ? (o/N) " -r
    if [[ ! $REPLY =~ ^[oO][uU]?[iI]?$ ]]; then
        log "Annulation par l'utilisateur."
        exit 1
    fi
fi

# ------------------------------------------------------------
# Avertissement avant exécution
# ------------------------------------------------------------
if [[ "$TARGET" == "localhost" ]]; then
    echo ""
    echo "================================================================"
    echo "  Le mot de passe sudo sera demandé une seule fois."
    echo "  Le Vault est déjà fourni via --vault-password-file."
    echo "================================================================"
    echo ""
elif [[ "$TARGET" == "vagrantvm" ]]; then
    echo ""
    echo "================================================================"
    echo "  Si Ansible demande un mot de passe, il s'agit de votre mot"
    echo "  de passe utilisateur sur la VM Vagrant (sudo / become), PAS"
    echo "  du mot de passe Vault."
    echo "  Le Vault est déjà fourni via --vault-password-file."
    echo "================================================================"
    echo ""
fi

# ------------------------------------------------------------
# Mot de passe sudo (become) — demandé une seule fois
# ------------------------------------------------------------
if [[ "$TARGET" == "localhost" ]]; then
    echo ""
    read -rsp "Mot de passe sudo (become) : " BECOME_PASS
    echo ""
    export ANSIBLE_BECOME_PASS="$BECOME_PASS"
    unset BECOME_PASS
    trap 'unset ANSIBLE_BECOME_PASS' EXIT
fi

# ------------------------------------------------------------
# Construction de la commande Ansible
# ------------------------------------------------------------
ANSIBLE_CMD=(
    ansible-playbook site.yml
    -i "$INVENTORY_FILE"
    -l "$TARGET"
    --vault-password-file "$VAULT_PASS_FILE"
)

[[ "$CHECK_MODE" -eq 1 ]] && ANSIBLE_CMD+=(--check)
[[ -n "$TAGS" ]] && ANSIBLE_CMD+=(--tags "$TAGS")
[[ -n "$SKIP_TAGS" ]] && ANSIBLE_CMD+=(--skip-tags "$SKIP_TAGS")
[[ -n "$EXTRA_VARS" ]] && ANSIBLE_CMD+=(--extra-vars "$EXTRA_VARS")

log "Commande exécutée : ${ANSIBLE_CMD[*]}"

# ------------------------------------------------------------
# Exécution du playbook
# ------------------------------------------------------------
"${ANSIBLE_CMD[@]}" \
  > >(tee -a "$LOGFILE") \
  2> >(tee -a "$LOGFILE")

log "===== Provisioning terminé ====="
log "Log complet disponible dans : $LOGFILE"

# ------------------------------------------------------------
# Vérification post-provisioning (optionnelle)
# ------------------------------------------------------------
if [[ "${VERIFY:-0}" -eq 1 ]]; then
    log "=== Vérification de l'état du poste ==="
    ansible-playbook tests/verify.yml \
        -i "$INVENTORY_FILE" -l "$TARGET" \
        --vault-password-file "$VAULT_PASS_FILE" \
        > >(tee -a "$LOGFILE") \
        2> >(tee -a "$LOGFILE")
fi
