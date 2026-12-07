#!/usr/bin/env bash
set -e

echo "============================================================"
echo "  Bootstrap du provisioning Fedora"
echo "============================================================"
echo ""

# ------------------------------------------------------------
# 1. Vérification de dnf (sécurité)
# ------------------------------------------------------------
if ! command -v dnf >/dev/null 2>&1; then
    echo "[ERREUR] Ce script est prévu pour Fedora (dnf introuvable)."
    exit 1
fi

# ------------------------------------------------------------
# 2. Installation des dépendances minimales
# ------------------------------------------------------------
packages=(
    make
    ansible
    git
)

echo "[bootstrap] Installation des dépendances minimales…"
sudo dnf install -y "${packages[@]}"

echo "[bootstrap] ✔ make, ansible et git sont installés"
echo ""

# ------------------------------------------------------------
# 3. Gestion du mot de passe Ansible Vault
# ------------------------------------------------------------
VAULT_DIR=".vault"
VAULT_FILE="$VAULT_DIR/vault_pass.txt"

if [ ! -d "$VAULT_DIR" ]; then
    echo "[bootstrap] Création du dossier $VAULT_DIR"
    mkdir -p "$VAULT_DIR"
fi

if [ ! -f "$VAULT_FILE" ]; then
    echo "[bootstrap] Aucun fichier $VAULT_FILE trouvé."
    echo -n "Entrez le mot de passe Ansible Vault : "
    read -rs VAULT_PASS
    echo ""
    # Sécuriser l'écriture du mot de passe : créer avec permissions restrictives
    OLD_UMASK=$(umask)
    umask 077
    echo "$VAULT_PASS" > "$VAULT_FILE"
    umask "$OLD_UMASK"
    chmod 600 "$VAULT_FILE"
    echo "[bootstrap] ✔ Fichier $VAULT_FILE créé"
else
    echo "[bootstrap] ✔ Fichier $VAULT_FILE déjà présent"
fi

# ------------------------------------------------------------
# 4. Créer group_vars/all.yml depuis l'exemple si absent
# ------------------------------------------------------------
GROUP_VARS_FILE="group_vars/all.yml"
GROUP_VARS_EXAMPLE="group_vars/all.yml.example"

if [ ! -f "$GROUP_VARS_FILE" ] && [ -f "$GROUP_VARS_EXAMPLE" ]; then
    echo "[bootstrap] Création de $GROUP_VARS_FILE depuis l'exemple"
    cp "$GROUP_VARS_EXAMPLE" "$GROUP_VARS_FILE"
    echo "[bootstrap] ✔ Fichier $GROUP_VARS_FILE créé (à adapter selon vos besoins)"
elif [ -f "$GROUP_VARS_FILE" ]; then
    echo "[bootstrap] ✔ Fichier $GROUP_VARS_FILE déjà présent"
fi

echo ""
echo "============================================================"
echo "  Bootstrap terminé"
echo "  Vous pouvez maintenant lancer : ./provision-workstation.sh --check --target localhost"
echo "  ou directement : ./provision-workstation.sh --target localhost"
echo "============================================================"
echo ""
