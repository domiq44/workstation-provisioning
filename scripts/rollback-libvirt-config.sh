#!/usr/bin/env bash
# ------------------------------------------------------------
# Rollback de la configuration libvirt_config
# Défait les modifications du rôle roles/libvirt_config
# (firewalld, sysctl, réseau libvirt, plugins Vagrant)
# ------------------------------------------------------------
set -euo pipefail

echo "=== Rollback libvirt_config ==="

# 1. firewalld : retirer les règles de la zone libvirt
if command -v firewall-cmd &>/dev/null && firewall-cmd --state &>/dev/null; then
  echo "-> firewalld : retrait masquerade/forward/source (zone libvirt)"
  sudo firewall-cmd --zone=libvirt --remove-masquerade --permanent 2>/dev/null || true
  sudo firewall-cmd --zone=libvirt --remove-forward --permanent 2>/dev/null || true
  sudo firewall-cmd --zone=libvirt --remove-source=192.168.121.0/24 --permanent 2>/dev/null || true
  sudo firewall-cmd --permanent --direct --remove-rule ipv4 filter FORWARD 0 -i virbr0 -j ACCEPT 2>/dev/null || true
  sudo firewall-cmd --permanent --direct --remove-rule ipv4 filter FORWARD 0 -o virbr0 -j ACCEPT 2>/dev/null || true
  sudo firewall-cmd --reload
fi

# 2. sysctl : supprimer les fichiers déposés
echo "-> sysctl : suppression /etc/sysctl.d/99-ipforward.conf et 99-rpfilter.conf"
sudo rm -f /etc/sysctl.d/99-ipforward.conf /etc/sysctl.d/99-rpfilter.conf
sudo sysctl --system &>/dev/null || true

# 3. Réseau libvirt default : destroy + undefine
if command -v virsh &>/dev/null; then
  echo "-> libvirt : destroy + undefine réseau default"
  sudo virsh net-destroy default 2>/dev/null || true
  sudo virsh net-undefine default 2>/dev/null || true
fi

# 4. Config utilisateur libvirt
echo "-> libvirt : suppression ~/.config/libvirt"
rm -rf "${HOME}/.config/libvirt"

# 5. Plugins Vagrant
if command -v vagrant &>/dev/null; then
  echo "-> vagrant : uninstall plugins vagrant-libvirt / vagrant-mutate"
  vagrant plugin uninstall vagrant-libvirt 2>/dev/null || true
  vagrant plugin uninstall vagrant-mutate 2>/dev/null || true
fi

echo "=== Rollback terminé ==="