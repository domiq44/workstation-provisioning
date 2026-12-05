# Gestion du mot de passe Ansible Vault

## Où est stocké le mot de passe

Le mot de passe Vault est dans `.vault/vault_pass.txt` (gitignoré, créé par `bootstrap.sh`).

Ce fichier contient le mot de passe en clair avec des permissions restrictives (`chmod 600`).

## Si le fichier existe encore

Lisez-le directement :

```bash
cat .vault/vault_pass.txt
```

## Si le fichier est perdu ou supprimé

Il n'y a **pas de backup automatique**. Vous devez recréer le fichier manuellement :

```bash
# 1. Supprimer l'ancien fichier s'il existe encore
rm -f .vault/vault_pass.txt

# 2. Relancer le bootstrap pour recréer le mot de passe
./bootstrap.sh
# Entrez un nouveau mot de passe quand demandé
```

## ⚠️ Conséquence sur les fichiers déjà chiffrés

Tout contenu chiffré avec l'ancien mot de passe (fichiers `.vault.yml`) deviendra illisible avec le nouveau mot de passe. Vous devrez les rechiffrer :

```bash
ansible-vault rekey <fichier>.vault.yml
```

## Sécurité

- Le fichier `.vault/` est exclu du versionnage (`.gitignore`).
- Le script `bootstrap.sh` utilise `umask 077` avant d'écrire le mot de passe, pour éviter toute fenêtre d'exposition avec des permissions trop larges.
- Ne partagez jamais le contenu de `.vault/vault_pass.txt`.
