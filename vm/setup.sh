#!/bin/bash
# Ateliers 1 et 3 : Java 21, Maven, Git, Jenkins, puis le script du professeur.
# Relançable sans risque. Dans une VM existante : sudo bash setup.sh
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
[ -f "$DIR/install_devops_tools.sh" ] || DIR=/vagrant

# Attendre si Ubuntu fait une mise à jour automatique au démarrage
echo 'DPkg::Lock::Timeout "600";' > /etc/apt/apt.conf.d/99-attente-verrou
# Utiliser l'espace libre du disque de la VM, s'il y en a
lvextend -r -l +100%FREE /dev/ubuntu-vg/ubuntu-lv 2>/dev/null || true

echo "=== Java 21, Maven, Git ==="
apt-get update
apt-get install -y fontconfig openjdk-21-jdk maven git curl wget ca-certificates gnupg
JAVA_DIR=/usr/lib/jvm/java-21-openjdk-amd64
grep -q '^JAVA_HOME=' /etc/environment || echo "JAVA_HOME=\"$JAVA_DIR\"" >> /etc/environment
grep -q '^M2_HOME='   /etc/environment || echo 'M2_HOME="/usr/share/maven"' >> /etc/environment
# apt peut avoir installé un autre Java avec Maven : on impose le 21
update-alternatives --set java  "$JAVA_DIR/bin/java"
update-alternatives --set javac "$JAVA_DIR/bin/javac"

echo "=== Jenkins ==="
if ! dpkg -s jenkins >/dev/null 2>&1; then
  install -m 0755 -d /etc/apt/keyrings
  wget -qO /etc/apt/keyrings/jenkins-keyring.asc https://pkg.jenkins.io/debian-stable/jenkins.io-2026.key
  echo "deb [signed-by=/etc/apt/keyrings/jenkins-keyring.asc] https://pkg.jenkins.io/debian-stable binary/" \
    > /etc/apt/sources.list.d/jenkins.list
  apt-get update
  apt-get install -y jenkins
fi
systemctl enable --now jenkins

echo "=== Script du professeur (Docker, images, kubectl, Minikube) ==="
if command -v docker >/dev/null && command -v minikube >/dev/null; then
  echo "Déjà installé."
else
  # sinon gpg demande une confirmation si une première tentative a échoué
  rm -f /etc/apt/keyrings/docker.gpg
  tr -d '\r' < "$DIR/install_devops_tools.sh" > /tmp/install_devops_tools.sh
  bash /tmp/install_devops_tools.sh
fi

echo "=== Droits et réglages ==="
usermod -aG docker vagrant
usermod -aG docker jenkins          # Jenkins doit pouvoir lancer docker
echo 'vm.max_map_count=524288' > /etc/sysctl.d/99-sonarqube.conf   # exigé par SonarQube
sysctl --system >/dev/null
systemctl restart jenkins

echo
java -version 2>&1 | head -1; mvn -version | head -1; docker --version; minikube version --short
echo "Jenkins : http://192.168.33.10:8080"
if [ -f /var/lib/jenkins/secrets/initialAdminPassword ]; then
  echo "Mot de passe initial : sudo cat /var/lib/jenkins/secrets/initialAdminPassword"
fi
