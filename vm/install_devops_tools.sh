#!/bin/bash
# ==================================================
# Script d'installation des outils DevOps
# Module DevOps — ESPRIT UP ASI
# © 2025-2026
# ==================================================
#
# GUIDE D'INSTALLATION :
#
# Prérequis :
#   - VM Ubuntu 22.04 opérationnelle (voir Atelier 1)
#   - Jenkins installé et en cours d'exécution (voir Atelier 2)
#   - Java 21 et Maven installés
#
# Étapes :
#   1. Copier ce fichier dans votre VM Ubuntu :
#      cp install_devops_tools.sh /home/vagrant/
#
#   2. Se connecter à la VM :
#      vagrant ssh
#
#   3. Rendre le script exécutable :
#      chmod +x install_devops_tools.sh
#
#   4. Exécuter le script :
#      ./install_devops_tools.sh
#
# Ce script installe :
#   - Docker + Docker Compose
#   - Images Docker : SonarQube, Nexus, Prometheus, Grafana
#   - kubectl
#   - Minikube (sans démarrage)
#
# Pour démarrer Minikube après installation :
#   minikube start --driver=docker --cpus=2 --memory=2048 --disk-size=20g
#
# ==================================================

set -e

echo "=================================================="
echo "######## DevOps Tools Installation Script ########"
echo "=================================================="

# ======================================================
# DOCKER
# ======================================================
echo ""
echo "######## Installing Docker #########"

sudo apt-get update
sudo apt-get install -y ca-certificates curl gnupg

sudo install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
sudo chmod a+r /etc/apt/keyrings/docker.gpg

echo \
  "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu \
  $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | \
  sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

sudo apt-get update
sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

sudo systemctl start docker
sudo systemctl enable docker

# Ajouter vagrant au groupe docker pour éviter sudo
sudo usermod -aG docker vagrant

echo "######## Docker installed ✅ #########"
docker --version

# ======================================================
# DOCKER COMPOSE (standalone)
# ======================================================
echo ""
echo "######## Installing Docker Compose #########"

sudo curl -L "https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m)" \
  -o /usr/local/bin/docker-compose
sudo chmod +x /usr/local/bin/docker-compose

echo "######## Docker Compose installed ✅ #########"
docker-compose --version

# ======================================================
# PULL DOCKER IMAGES
# ======================================================
echo ""
echo "######## Pulling SonarQube container #########"
sudo docker pull sonarqube

echo ""
echo "######## Pulling Nexus container #########"
sudo docker pull sonatype/nexus3

echo ""
echo "######## Pulling Prometheus container #########"
sudo docker pull prom/prometheus

echo ""
echo "######## Pulling Grafana container #########"
sudo docker pull grafana/grafana

echo ""
echo "######## All Docker images pulled ✅ #########"
sudo docker images

# ======================================================
# KUBECTL
# ======================================================
echo ""
echo "######## Installing kubectl #########"

curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
sudo install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl
rm kubectl

echo "######## kubectl installed ✅ #########"
kubectl version --client

# ======================================================
# MINIKUBE (installation uniquement — pas de démarrage)
# ======================================================
echo ""
echo "######## Installing Minikube #########"

curl -LO https://storage.googleapis.com/minikube/releases/latest/minikube-linux-amd64
sudo install minikube-linux-amd64 /usr/local/bin/minikube
rm minikube-linux-amd64

echo "######## Minikube installed ✅ #########"
minikube version

# ======================================================
# RÉSUMÉ
# ======================================================
echo ""
echo "=================================================="
echo "######## Installation Summary ✅ #########"
echo "=================================================="
echo ""
echo "Docker         : $(docker --version)"
echo "Docker Compose : $(docker-compose --version)"
echo "kubectl        : $(kubectl version --client --short 2>/dev/null)"
echo "Minikube       : $(minikube version --short)"
echo "Java           : $(java -version 2>&1 | head -1)"
echo "Maven          : $(mvn -version 2>&1 | head -1)"
echo ""
echo "Docker Images disponibles :"
sudo docker images --format "table {{.Repository}}\t{{.Tag}}\t{{.Size}}"
echo ""
echo "=================================================="
echo "Installation terminée avec succès ! 🎉"
echo ""
echo "Pour démarrer Minikube quand vous êtes prêt :"
echo "minikube start --driver=docker --cpus=2 --memory=2048 --disk-size=20g"
echo "=================================================="
