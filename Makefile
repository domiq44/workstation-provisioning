# ------------------------------------------------------------
# Makefile pour workstation-provisioning
# ------------------------------------------------------------

TARGET ?= localhost
SKIP_TAGS ?=
SCRIPT = ./provision-workstation.sh

.PHONY: help run check dry tags list-tags galaxy-install lint libvirt-fix arbo test-vagrant test idempotence validate verify

help:
	@echo "Commandes disponibles :"
	@echo "  make run                 Lance le provisioning complet"
	@echo "  make check               Lance Ansible en mode --check"
	@echo "  make dry                 Simule l'exécution (dry-run)"
	@echo "  make tags TAGS=x         Lance uniquement certains tags"
	@echo "  make list-tags           Affiche les tags disponibles"
	@echo "  make galaxy-install      Installe les rôles Galaxy"
	@echo "  make lint                Vérifie la syntaxe Ansible (syntax-check + ansible-lint si disponible)"
	@echo "  make validate            Valide la cohérence interne (handlers, syntaxe, fichiers)"
	@echo "  make verify              Vérifie l'état du poste après provisioning"
	@echo "  make libvirt-fix         Applique uniquement la recette libvirt/firewalld"
	@echo "  make test-vagrant        Lance le test d'intégration Vagrant/libvirt"
	@echo "  make test                Lance tous les tests"
	@echo "  make idempotence         Vérifie l'idempotence (second run, changed doit être 0)"
	@echo "  make arbo                Génère l'arborescence du projet"
	@echo ""
	@echo "Variables :"
	@echo "  TARGET       Cible (localhost, vagrantvm). Défaut: localhost"
	@echo "  TAGS         Tags à exécuter uniquement"
	@echo "  SKIP_TAGS    Tags à exclure"
	@echo ""
	@echo "Exemples :"
	@echo "  make run TARGET=vagrantvm"
	@echo "  make check TARGET=vagrantvm SKIP_TAGS=git"
	@echo "  make tags TAGS=git TARGET=vagrantvm"
	@echo "  make libvirt-fix TARGET=vagrantvm"
	@echo "  make idempotence TARGET=vagrantvm"
	@echo "  make test-vagrant"
	@echo "  make arbo"

run:
	$(SCRIPT) $(if $(TAGS),--tags "$(TAGS)") $(if $(SKIP_TAGS),--skip-tags "$(SKIP_TAGS)") --target "$(TARGET)"

check:
	$(SCRIPT) --check $(if $(SKIP_TAGS),--skip-tags "$(SKIP_TAGS)") --target "$(TARGET)"

dry:
	$(SCRIPT) --dry-run $(if $(SKIP_TAGS),--skip-tags "$(SKIP_TAGS)") --target "$(TARGET)"

tags:
	$(SCRIPT) --tags "$(TAGS)" $(if $(SKIP_TAGS),--skip-tags "$(SKIP_TAGS)") --target "$(TARGET)"

list-tags:
	ansible-playbook site.yml --list-tags

galaxy-install:
	ansible-galaxy install -r requirements.yml

lint:
	@echo "=== Vérification syntaxe Ansible ==="
	ansible-playbook site.yml --syntax-check
	@if command -v ansible-lint >/dev/null 2>&1; then \
		echo "=== Vérification ansible-lint ==="; \
		ansible-lint; \
	else \
		echo "[INFO] ansible-lint non installé, ignoré."; \
	fi

validate:
	@echo "=== Validation du projet ==="
	bash scripts/validate.sh

verify:
	@echo "=== Vérification de l'état du poste ==="
	ansible-playbook tests/verify.yml -i inventory/hosts -l localhost --vault-password-file .vault/vault_pass.txt --ask-become-pass

# ------------------------------------------------------------
# Cible pratique : appliquer uniquement la recette libvirt/firewalld
# ------------------------------------------------------------
libvirt-fix:
	$(SCRIPT) --tags "libvirt_fix" $(if $(SKIP_TAGS),--skip-tags "$(SKIP_TAGS)") --target "$(TARGET)"

# ------------------------------------------------------------
# Vérification d'idempotence
# ------------------------------------------------------------
idempotence:
	@echo "=== Premier run ==="
	$(SCRIPT) $(if $(TAGS),--tags "$(TAGS)") $(if $(SKIP_TAGS),--skip-tags "$(SKIP_TAGS)") --target "$(TARGET)" > /tmp/idempotence_run1.log 2>&1 || (echo "ÉCHEC premier run"; exit 1)
	@echo "=== Second run (vérification idempotence) ==="
	$(SCRIPT) $(if $(TAGS),--tags "$(TAGS)") $(if $(SKIP_TAGS),--skip-tags "$(SKIP_TAGS)") --target "$(TARGET)" > /tmp/idempotence_run2.log 2>&1 || (echo "ÉCHEC second run"; exit 1)
	@if grep -q "failed=[1-9]" /tmp/idempotence_run2.log; then \
		echo "ÉCHEC idempotence : des échecs détectés au second run."; \
		exit 1; \
	elif grep -q "changed=[1-9]" /tmp/idempotence_run2.log; then \
		echo "ATTENTION idempotence : des changements détectés au second run."; \
		grep "changed=" /tmp/idempotence_run2.log; \
		exit 1; \
	else \
		echo "✔ Idempotence validée : second run sans changements ni échecs."; \
	fi

# ------------------------------------------------------------
# Tests d'intégration
# ------------------------------------------------------------
test-vagrant:
	ansible-playbook tests/virtualization_test.yml --tags virtualization_test

test: test-vagrant

# ------------------------------------------------------------
# Génération de l'arborescence du projet
# ------------------------------------------------------------
arbo:
	@tree -a --prune -I ".git|.ansible|logs|.vault" . > workstation-provisioning.txt
	@echo "Arborescence générée dans workstation-provisioning.txt"
