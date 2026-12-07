#!/usr/bin/env bash
# ------------------------------------------------------------
# Validation du projet workstation-provisioning
# Vérifie la cohérence interne avant exécution Ansible
# ------------------------------------------------------------
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ERRORS=0

echo "=== Validation de workstation-provisioning ==="
echo ""

# ------------------------------------------------------------
# 1. Vérifier que group_vars/all.yml.example existe
# ------------------------------------------------------------
if [ ! -f "$PROJECT_ROOT/group_vars/all.yml.example" ]; then
    echo "[ERREUR] group_vars/all.yml.example manquant"
    ERRORS=$((ERRORS + 1))
else
    echo "[OK] group_vars/all.yml.example présent"
fi

# ------------------------------------------------------------
# 2. Vérifier la syntaxe Ansible
# ------------------------------------------------------------
if ansible-playbook "$PROJECT_ROOT/site.yml" --syntax-check >/dev/null 2>&1; then
    echo "[OK] Syntaxe Ansible valide"
else
    echo "[ERREUR] Syntaxe Ansible invalide"
    ERRORS=$((ERRORS + 1))
fi

# ------------------------------------------------------------
# 3. Vérifier que chaque notify a un handler correspondant
# ------------------------------------------------------------
echo ""
echo "--- Vérification des handlers ---"

# Récupérer tous les notify dans les tâches (une valeur par ligne, espaces préservés)
NOTIFIES=$(grep -r "notify:" "$PROJECT_ROOT/roles" --include="*.yml" 2>/dev/null | sed 's/.*notify: *//' | tr -d "'\"" | sort -u || true)

# Fichier temporaire pour compter les erreurs de handlers
HANDLER_ERRORS_FILE=$(mktemp)
echo "0" > "$HANDLER_ERRORS_FILE"

# Écrire les notify dans un fichier temporaire pour éviter le subshell du pipe
NOTIFIES_FILE=$(mktemp)
echo "$NOTIFIES" > "$NOTIFIES_FILE"

# Vérifier chaque notify
while IFS= read -r notify; do
    [ -z "$notify" ] && continue
    # Chercher si ce nom de handler existe dans les fichiers handlers
    HANDLER_FOUND=$(grep -rlE "^[[:space:]]*- name: ${notify}$" "$PROJECT_ROOT/roles" --include="*.yml" 2>/dev/null | grep "handlers" | head -1 || true)
    if [ -n "$HANDLER_FOUND" ]; then
        echo "[OK] Handler '${notify}' trouvé dans $HANDLER_FOUND"
    else
        echo "[ERREUR] Handler '${notify}' introuvable dans les fichiers handlers"
        CURRENT=$(cat "$HANDLER_ERRORS_FILE")
        echo "$((CURRENT + 1))" > "$HANDLER_ERRORS_FILE"
    fi
done < "$NOTIFIES_FILE"
rm -f "$NOTIFIES_FILE"

# Récupérer le nombre d'erreurs de handlers
HANDLER_ERRORS=$(cat "$HANDLER_ERRORS_FILE")
rm -f "$HANDLER_ERRORS_FILE"
ERRORS=$((ERRORS + HANDLER_ERRORS))

if [ -z "$NOTIFIES" ]; then
    echo "[INFO] Aucun notify trouvé (pas de handlers à vérifier)"
fi

# ------------------------------------------------------------
# 4. Vérifier que les fichiers de référence existent
# ------------------------------------------------------------
echo ""
echo "--- Vérification des fichiers de référence ---"

for f in ansible.cfg requirements.yml inventory/hosts site.yml; do
    if [ -f "$PROJECT_ROOT/$f" ]; then
        echo "[OK] $f présent"
    else
        echo "[ERREUR] $f manquant"
        ERRORS=$((ERRORS + 1))
    fi
done

# ------------------------------------------------------------
# 5. Vérifier ansible-lint si disponible
# ------------------------------------------------------------
if command -v ansible-lint >/dev/null 2>&1; then
    echo ""
    echo "--- Vérification ansible-lint ---"
    if ansible-lint "$PROJECT_ROOT" >/dev/null 2>&1; then
        echo "[OK] ansible-lint valide"
    else
        echo "[ERREUR] ansible-lint a trouvé des violations"
        ERRORS=$((ERRORS + 1))
    fi
else
    echo "[INFO] ansible-lint non installé (installation optionnelle : pip3 install ansible-lint)"
fi

# ------------------------------------------------------------
# Résultat final
# ------------------------------------------------------------
echo ""
echo "============================================================"
if [ $ERRORS -eq 0 ]; then
    echo "✅ Validation réussie : aucun problème détecté"
    exit 0
else
    echo "❌ Validation échouée : $ERRORS erreur(s) détectée(s)"
    exit 1
fi
